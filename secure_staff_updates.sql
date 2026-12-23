-- BAJUSEMAK OMS security migration for the database schema already created.
-- Run this AFTER the original SQL that created profiles, orders, activity_log,
-- is_admin(), the order activity trigger, and update_order_status().

-- Staff should not be able to update arbitrary order fields directly.
-- Admins retain full edit access; staff change status only through the RPC below.
do $$
declare p record;
begin
  for p in
    select policyname from pg_policies
    where schemaname = 'public' and tablename = 'orders' and cmd = 'UPDATE'
  loop
    execute format('drop policy if exists %I on public.orders', p.policyname);
  end loop;
end $$;

create policy "Admins can update orders" on public.orders
for update to authenticated
using (public.is_admin())
with check (public.is_admin());

create or replace function public.update_order_status(p_order_id uuid, p_status text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_role text;
begin
  if auth.uid() is null then
    raise exception 'Sila log masuk terlebih dahulu.';
  end if;
  select role into v_role from public.profiles where id = auth.uid();
  if v_role is null then
    raise exception 'Akaun ini tiada akses BAJUSEMAK OMS.';
  end if;
  if p_status not in ('new','processing','shipped','completed','cancelled') then
    raise exception 'Status pesanan tidak sah.';
  end if;
  update public.orders set order_status = p_status where id = p_order_id;
  if not found then
    raise exception 'Pesanan tidak dijumpai.';
  end if;
end;
$$;

grant execute on function public.update_order_status(uuid,text) to authenticated;

-- Enable live updates for both orders and activity log, without duplicate errors.
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='orders') then
    alter publication supabase_realtime add table public.orders;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='activity_log') then
    alter publication supabase_realtime add table public.activity_log;
  end if;
end $$;
