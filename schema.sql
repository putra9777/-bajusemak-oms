-- BAJUSEMAK OMS canonical schema for a fresh Supabase project.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default 'Staff',
  role text not null default 'staff' check (role in ('admin','staff')),
  created_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  order_number bigint generated always as identity unique,
  customer_name text not null,
  phone text,
  address text,
  product text,
  quantity integer not null default 1 check (quantity > 0),
  total_amount numeric(12,2) not null default 0 check (total_amount >= 0),
  payment_status text not null default 'unpaid',
  order_status text not null default 'new' check (order_status in ('new','processing','shipped','completed','cancelled')),
  tracking_number text,
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.activity_log (
  id bigint generated always as identity primary key,
  order_id uuid references public.orders(id) on delete set null,
  user_id uuid references auth.users(id),
  action text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public
as $$ select exists(select 1 from public.profiles where id = auth.uid() and role = 'admin') $$;

create or replace function public.is_oms_user()
returns boolean language sql stable security definer set search_path = public
as $$ select exists(select 1 from public.profiles where id = auth.uid()) $$;

create or replace function public.handle_new_oms_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles(id,full_name,role)
  values(new.id,coalesce(nullif(new.raw_user_meta_data->>'full_name',''),'Staff'),'staff')
  on conflict(id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created_oms on auth.users;
create trigger on_auth_user_created_oms after insert on auth.users
for each row execute function public.handle_new_oms_user();

create or replace function public.log_order_activity()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.activity_log(order_id,user_id,action,details)
    values(new.id,auth.uid(),'order_created',jsonb_build_object('order_number',new.order_number));
    return new;
  elsif tg_op = 'UPDATE' then
    new.updated_at = now();
    if old.order_status is distinct from new.order_status then
      insert into public.activity_log(order_id,user_id,action,details)
      values(new.id,auth.uid(),'status_changed',jsonb_build_object('from',old.order_status,'to',new.order_status));
    else
      insert into public.activity_log(order_id,user_id,action,details)
      values(new.id,auth.uid(),'order_updated',jsonb_build_object('order_number',new.order_number));
    end if;
    return new;
  end if;
  return null;
end $$;

drop trigger if exists orders_activity_trigger on public.orders;
create trigger orders_activity_trigger after insert or update on public.orders
for each row execute function public.log_order_activity();

create or replace function public.update_order_status(p_order_id uuid,p_status text)
returns void language plpgsql security definer set search_path = public
as $$
begin
  if auth.uid() is null or not public.is_oms_user() then raise exception 'Akses tidak dibenarkan.'; end if;
  if p_status not in ('new','processing','shipped','completed','cancelled') then raise exception 'Status tidak sah.'; end if;
  update public.orders set order_status=p_status where id=p_order_id;
  if not found then raise exception 'Pesanan tidak dijumpai.'; end if;
end $$;
grant execute on function public.update_order_status(uuid,text) to authenticated;

alter table public.profiles enable row level security;
alter table public.orders enable row level security;
alter table public.activity_log enable row level security;

drop policy if exists "OMS users can read profiles" on public.profiles;
create policy "OMS users can read profiles" on public.profiles for select to authenticated using (public.is_oms_user());
drop policy if exists "Admins can manage profiles" on public.profiles;
create policy "Admins can manage profiles" on public.profiles for all to authenticated using (public.is_admin()) with check (public.is_admin());

drop policy if exists "OMS users can read orders" on public.orders;
create policy "OMS users can read orders" on public.orders for select to authenticated using (public.is_oms_user());
drop policy if exists "OMS users can create orders" on public.orders;
create policy "OMS users can create orders" on public.orders for insert to authenticated with check (public.is_oms_user() and created_by=auth.uid());
drop policy if exists "Admins can update orders" on public.orders;
create policy "Admins can update orders" on public.orders for update to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists "Only admins can delete orders" on public.orders;
create policy "Only admins can delete orders" on public.orders for delete to authenticated using (public.is_admin());

drop policy if exists "OMS users can read activity" on public.activity_log;
create policy "OMS users can read activity" on public.activity_log for select to authenticated using (public.is_oms_user());

-- Add tables to Supabase Realtime only if not already published.
do $$
begin
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='orders') then
    alter publication supabase_realtime add table public.orders;
  end if;
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='activity_log') then
    alter publication supabase_realtime add table public.activity_log;
  end if;
end $$;

-- After creating your first Auth user, promote it to admin:
-- update public.profiles set full_name='Admin Bajusemak', role='admin' where id='AUTH-USER-UUID';
