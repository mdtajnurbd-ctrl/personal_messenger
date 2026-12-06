create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  username text not null unique
    check (username ~ '^[a-z0-9_]{3,20}$' and username not in ('echo', 'support')),
  display_name text not null check (length(trim(display_name)) between 1 and 30),
  email text not null unique,
  mobile_number text not null
    check (mobile_number ~ '^\+[1-9][0-9]{7,14}$'),
  bio text not null default '',
  color text not null default '#0a7cff',
  role text not null default 'user' check (role in ('user', 'admin')),
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected')),
  locked boolean not null default false,
  banned boolean not null default false,
  banned_until timestamptz,
  created_at timestamptz not null default now()
);

create or replace function public.is_active_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles
    where id = (select auth.uid())
      and role = 'admin'
      and status = 'approved'
      and locked = false
      and banned = false
      and (banned_until is null or banned_until <= now())
  );
$$;

create or replace function public.create_profile_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  metadata jsonb := new.raw_user_meta_data;
begin
  insert into public.profiles (
    id, username, display_name, email, mobile_number, color
  )
  values (
    new.id,
    lower(coalesce(metadata ->> 'username', '')),
    coalesce(metadata ->> 'display_name', ''),
    lower(coalesce(new.email, '')),
    coalesce(metadata ->> 'mobile_number', ''),
    coalesce(metadata ->> 'color', '#0a7cff')
  );
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.create_profile_for_new_user();

create or replace function public.admin_set_approval(
  p_user_id uuid,
  p_approved boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_active_admin() then
    raise exception 'Administrator access required';
  end if;

  update public.profiles
  set status = case when p_approved then 'approved' else 'rejected' end
  where id = p_user_id and role <> 'admin';

  if not found then
    raise exception 'User does not exist or cannot be changed';
  end if;
end;
$$;

alter table public.profiles enable row level security;

revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
grant update (display_name, bio, color) on public.profiles to authenticated;

drop policy if exists "Users read own profile" on public.profiles;
create policy "Users read own profile"
  on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select public.is_active_admin()));

drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile"
  on public.profiles for update to authenticated
  using (
    id = (select auth.uid())
    and status = 'approved'
    and locked = false
    and banned = false
    and (banned_until is null or banned_until <= now())
  )
  with check (id = (select auth.uid()));

revoke all on function public.admin_set_approval(uuid, boolean) from public, anon;
grant execute on function public.admin_set_approval(uuid, boolean) to authenticated;
