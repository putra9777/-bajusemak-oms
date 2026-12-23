-- BAJUSEMAK OMS security hardening for the EXISTING project.
-- Run once in Supabase SQL Editor after the original schema has been run.
-- This does not delete or recreate any data.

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
  if v_role not in ('admin', 'staff') or v_role is null then
    raise exception 'Akaun ini tiada akses BAJUSEMAK OMS.';
  end if;

  if p_status not in ('new', 'processing', 'shipped', 'completed', 'cancelled') then
    raise exception 'Status pesanan tidak sah.';
  end if;

  update public.orders
     set order_status = p_status,
         updated_at = now()
   where id = p_order_id;

  if not found then
    raise exception 'Pesanan tidak dijumpai.';
  end if;
end;
$$;

revoke all on function public.update_order_status(uuid, text) from public, anon;
grant execute on function public.update_order_status(uuid, text) to authenticated;

-- Direct edits and deletes remain admin-only. Staff use the RPC above for status changes.
drop policy if exists "Admins can update orders" on public.orders;
create policy "Admins can update orders" on public.orders
  for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "Only admins can delete orders" on public.orders;
create policy "Only admins can delete orders" on public.orders
  for delete to authenticated
  using (public.is_admin());

-- Enable realtime updates if the tables are not already in the publication.
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='orders') then
    alter publication supabase_realtime add table public.orders;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='activity_log') then
    alter publication supabase_realtime add table public.activity_log;
  end if;
end $$;
