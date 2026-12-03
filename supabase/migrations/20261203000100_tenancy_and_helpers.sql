-- M0 · Tenancy, roles and RLS helper functions.
-- Every table: id uuid pk, org_id uuid not null, created_at, updated_at, RLS on.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------
create type public.user_role as enum ('owner', 'admin', 'ops', 'rep', 'installer', 'agent', 'merchant');

-- ---------------------------------------------------------------------------
-- Shared trigger: keep updated_at fresh
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- orgs
-- org_id on orgs is the org's own id (kept so every table carries org_id).
-- ---------------------------------------------------------------------------
create table public.orgs (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null generated always as (id) stored,
  slug text not null unique,
  name text not null,
  branding jsonb not null default '{}'::jsonb,
  settings jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.orgs enable row level security;
create trigger orgs_updated_at before update on public.orgs
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- profiles (one per auth user)
-- ---------------------------------------------------------------------------
create table public.profiles (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.orgs (id) on delete cascade,
  user_id uuid not null unique references auth.users (id) on delete cascade,
  full_name text not null default '',
  role public.user_role not null,
  phone text,
  email_signature text,
  calendly_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index profiles_org_idx on public.profiles (org_id);
alter table public.profiles enable row level security;
create trigger profiles_updated_at before update on public.profiles
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Helper functions. SECURITY DEFINER so policies can read profiles without
-- recursing into profiles' own RLS. All are STABLE and pin search_path.
-- ---------------------------------------------------------------------------
create or replace function public.current_profile_id()
returns uuid
language sql stable security definer
set search_path = ''
as $$
  select p.id from public.profiles p where p.user_id = auth.uid()
$$;

create or replace function public.current_org()
returns uuid
language sql stable security definer
set search_path = ''
as $$
  select p.org_id from public.profiles p where p.user_id = auth.uid()
$$;

create or replace function public.current_app_role()
returns public.user_role
language sql stable security definer
set search_path = ''
as $$
  select p.role from public.profiles p where p.user_id = auth.uid()
$$;

create or replace function public.has_role(variadic roles public.user_role[])
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select coalesce(
    (select p.role = any (roles) from public.profiles p where p.user_id = auth.uid()),
    false
  )
$$;

-- Staff = IPS employees. Agents and merchants are outside users.
create or replace function public.is_staff()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select public.has_role('owner', 'admin', 'ops', 'rep', 'installer')
$$;

-- Staff who manage the whole pipeline (Denise, Dylan, Chris).
create or replace function public.is_manager()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select public.has_role('owner', 'admin', 'ops')
$$;

create or replace function public.is_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select public.has_role('owner', 'admin')
$$;

revoke execute on function public.current_profile_id() from public, anon;
revoke execute on function public.current_org() from public, anon;
revoke execute on function public.current_app_role() from public, anon;
revoke execute on function public.has_role(public.user_role[]) from public, anon;
revoke execute on function public.is_staff() from public, anon;
revoke execute on function public.is_manager() from public, anon;
revoke execute on function public.is_admin() from public, anon;
grant execute on function public.current_profile_id() to authenticated, service_role;
grant execute on function public.current_org() to authenticated, service_role;
grant execute on function public.current_app_role() to authenticated, service_role;
grant execute on function public.has_role(public.user_role[]) to authenticated, service_role;
grant execute on function public.is_staff() to authenticated, service_role;
grant execute on function public.is_manager() to authenticated, service_role;
grant execute on function public.is_admin() to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Policies: orgs + profiles
-- ---------------------------------------------------------------------------
create policy orgs_select_own on public.orgs
  for select to authenticated
  using (id = public.current_org());

create policy orgs_update_admin on public.orgs
  for update to authenticated
  using (id = public.current_org() and public.is_admin())
  with check (id = public.current_org() and public.is_admin());

-- Staff see everyone in their org; outside users see only themselves.
create policy profiles_select on public.profiles
  for select to authenticated
  using (
    user_id = auth.uid()
    or (org_id = public.current_org() and public.is_staff())
  );

-- Only owner/admin manage users and roles.
create policy profiles_admin_write on public.profiles
  for all to authenticated
  using (org_id = public.current_org() and public.is_admin())
  with check (org_id = public.current_org() and public.is_admin());

-- Anyone may edit their own contact details, but never their role or org.
create policy profiles_update_self on public.profiles
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create or replace function public.profiles_guard_self_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if (new.role is distinct from old.role or new.org_id is distinct from old.org_id
      or new.user_id is distinct from old.user_id)
     and auth.uid() is not null
     and not public.is_admin() then
    raise exception 'only an owner or admin can change role, org or user'
      using errcode = '42501';
  end if;
  return new;
end;
$$;
create trigger profiles_guard_self_update before update on public.profiles
  for each row execute function public.profiles_guard_self_update();
