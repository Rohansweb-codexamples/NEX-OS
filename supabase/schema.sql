-- NEXORA OS cloud schema
-- Run once in Supabase Dashboard -> SQL Editor.
-- This script creates Nexora-specific objects and does not drop or overwrite existing data.

create extension if not exists pgcrypto;

create table if not exists public.nexora_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'NEXORA user',
  home_mode text not null default 'personal' check (home_mode in ('personal','business')),
  setup_complete boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.nexora_profiles add column if not exists setup_complete boolean not null default false;
alter table public.nexora_profiles add column if not exists home_mode text not null default 'personal' check (home_mode in ('personal','business'));
alter table public.nexora_profiles add column if not exists display_name text not null default 'NEXORA user';
alter table public.nexora_profiles add column if not exists updated_at timestamptz not null default now();

create table if not exists public.nexora_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  settings jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

create table if not exists public.nexora_organisations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  enrollment_code_hash text not null,
  created_by uuid not null references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.nexora_org_members (
  organisation_id uuid not null references public.nexora_organisations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('owner','admin','member')),
  joined_at timestamptz not null default now(),
  primary key (organisation_id,user_id)
);

create table if not exists public.nexora_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  organisation_id uuid references public.nexora_organisations(id) on delete set null,
  device_name text not null default 'NEXORA device',
  device_label text,
  managed boolean not null default false,
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

create table if not exists public.nexora_apps (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  slug text not null,
  description text not null default '',
  icon text not null default '◇',
  favicon text,
  version text not null default '1.0.0',
  html_content text not null default '',
  visibility text not null default 'private' check (visibility in ('private','public')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(owner_id,slug)
);

create table if not exists public.nexora_app_installs (
  user_id uuid not null references auth.users(id) on delete cascade,
  app_id uuid not null references public.nexora_apps(id) on delete cascade,
  installed_at timestamptz not null default now(),
  primary key(user_id,app_id)
);

create table if not exists public.nexora_files (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  kind text not null default 'file' check(kind in ('file','folder')),
  storage_path text,
  mime_type text,
  size_bytes bigint,
  created_at timestamptz not null default now()
);

create index if not exists nexora_apps_visibility_idx on public.nexora_apps(visibility);
create index if not exists nexora_files_user_idx on public.nexora_files(user_id,created_at desc);
alter table public.nexora_devices add column if not exists device_key text;
alter table public.nexora_devices add column if not exists device_mode text not null default 'personal';
alter table public.nexora_devices add column if not exists is_kiosk boolean not null default false;
create unique index if not exists nexora_devices_user_device_key_idx on public.nexora_devices(user_id,device_key) where device_key is not null;
create index if not exists nexora_devices_user_idx on public.nexora_devices(user_id);
-- Existing installations may have created nexora_devices before organisation support was added.
alter table public.nexora_devices add column if not exists organisation_id uuid references public.nexora_organisations(id) on delete set null;

-- PIN hashes are only accessible through the authenticated security-definer functions below.
create table if not exists public.nexora_security (
  user_id uuid primary key references auth.users(id) on delete cascade,
  pin_hash text not null,
  pin_updated_at timestamptz not null default now()
);
alter table public.nexora_security enable row level security;

alter table public.nexora_profiles enable row level security;
alter table public.nexora_settings enable row level security;
alter table public.nexora_organisations enable row level security;
alter table public.nexora_org_members enable row level security;
alter table public.nexora_devices enable row level security;
alter table public.nexora_apps enable row level security;
alter table public.nexora_app_installs enable row level security;
alter table public.nexora_files enable row level security;

do $$ begin
 create policy "profile owner read" on public.nexora_profiles for select to authenticated using(user_id=auth.uid());
exception when duplicate_object then null; end $$;
do $$ begin
 create policy "profile owner insert" on public.nexora_profiles for insert to authenticated with check(user_id=auth.uid());
exception when duplicate_object then null; end $$;
do $$ begin
 drop policy if exists "profile owner update" on public.nexora_profiles;
 create policy "profile owner update" on public.nexora_profiles for update to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
exception when duplicate_object then null; end $$;
do $$ begin
 create policy "settings owner all" on public.nexora_settings for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
exception when duplicate_object then null; end $$;
do $$ begin
 create policy "org members see own memberships" on public.nexora_org_members for select to authenticated using(user_id=auth.uid());
exception when duplicate_object then null; end $$;
do $$ begin
 create policy "org members see org" on public.nexora_organisations for select to authenticated using(exists(select 1 from public.nexora_org_members m where m.organisation_id=id and m.user_id=auth.uid()));
exception when duplicate_object then null; end $$;
do $$ begin
 create policy "device owner all" on public.nexora_devices for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
exception when duplicate_object then null; end $$;
do $$ begin
 create policy "apps visible or owned" on public.nexora_apps for select to authenticated using(visibility='public' or owner_id=auth.uid());
exception when duplicate_object then null; end $$;
do $$ begin
 create policy "app owner insert" on public.nexora_apps for insert to authenticated with check(owner_id=auth.uid());
exception when duplicate_object then null; end $$;
do $$ begin
 create policy "app owner update" on public.nexora_apps for update to authenticated using(owner_id=auth.uid()) with check(owner_id=auth.uid());
exception when duplicate_object then null; end $$;
do $$ begin
 create policy "app owner delete" on public.nexora_apps for delete to authenticated using(owner_id=auth.uid());
exception when duplicate_object then null; end $$;
do $$ begin
 create policy "install owner all" on public.nexora_app_installs for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
exception when duplicate_object then null; end $$;
do $$ begin
 create policy "files owner all" on public.nexora_files for all to authenticated using(user_id=auth.uid()) with check(user_id=auth.uid());
exception when duplicate_object then null; end $$;

 
-- Final setup transaction: save profile, computer and a one-way PIN hash together.
create or replace function public.nexora_finish_setup(
  p_display_name text,
  p_home_mode text,
  p_device_name text,
  p_device_key text,
  p_device_mode text,
  p_is_kiosk boolean,
  p_pin text,
  p_company_name text default null
) returns jsonb
language plpgsql
security definer
set search_path=public,extensions
as $nexora$
declare
  v_user uuid := auth.uid();
  v_org_id uuid;
  v_slug text;
begin
  if v_user is null then raise exception 'Sign in required'; end if;
  if p_home_mode not in ('personal','business') then raise exception 'Invalid workspace type'; end if;
  if length(trim(coalesce(p_device_name,''))) < 2 then raise exception 'Enter a valid computer name'; end if;
  if p_device_key is null or length(p_device_key) < 12 then raise exception 'Invalid device identity'; end if;
  if length(coalesce(p_pin,'')) <> 6 or p_pin !~ '^[0-9]+$' then raise exception 'PIN must contain exactly six digits'; end if;
  if p_home_mode='business' and p_device_mode <> 'enrol' and length(trim(coalesce(p_company_name,''))) < 2 then
    raise exception 'Enter an organisation name';
  end if;

  if p_home_mode='business' and p_device_mode <> 'enrol' then
    v_slug := regexp_replace(lower(trim(p_company_name)),'[^a-z0-9]+','-','g') || '-' || substr(gen_random_uuid()::text,1,6);
    insert into public.nexora_organisations(name,slug,enrollment_code_hash,created_by)
    values(trim(p_company_name),v_slug,encode(digest(gen_random_bytes(24),'sha256'),'hex'),v_user)
    returning id into v_org_id;
    insert into public.nexora_org_members(organisation_id,user_id,role)
    values(v_org_id,v_user,'owner') on conflict(organisation_id,user_id) do nothing;
  elsif p_home_mode='business' then
    select organisation_id into v_org_id from public.nexora_org_members
    where user_id=v_user order by joined_at desc limit 1;
    if v_org_id is null then raise exception 'This account is not enrolled in an organisation'; end if;
  end if;

  insert into public.nexora_profiles(user_id,display_name,home_mode,setup_complete,updated_at)
  values(v_user,trim(p_display_name),p_home_mode,true,now())
  on conflict(user_id) do update set display_name=excluded.display_name,home_mode=excluded.home_mode,setup_complete=true,updated_at=now();

  insert into public.nexora_security(user_id,pin_hash,pin_updated_at)
  values(v_user,crypt(p_pin,gen_salt('bf')),now())
  on conflict(user_id) do update set pin_hash=excluded.pin_hash,pin_updated_at=now();

  insert into public.nexora_devices(user_id,organisation_id,device_name,device_key,device_mode,managed,is_kiosk,last_seen_at)
  values(v_user,v_org_id,trim(p_device_name),p_device_key,p_device_mode,(p_home_mode='business' and p_device_mode in ('enrol','kiosk')),coalesce(p_is_kiosk,false),now())
  on conflict(user_id,device_key) where device_key is not null
  do update set organisation_id=excluded.organisation_id,device_name=excluded.device_name,device_mode=excluded.device_mode,managed=excluded.managed,is_kiosk=excluded.is_kiosk,last_seen_at=now();

  return jsonb_build_object('success',true,'profile_created',true,'device_registered',true,'pin_saved',true);
end;
$nexora$;
revoke all on function public.nexora_finish_setup(text,text,text,text,text,boolean,text,text) from public;
grant execute on function public.nexora_finish_setup(text,text,text,text,text,boolean,text,text) to authenticated;

-- Organisation creation keeps the enrollment code as a one-way hash.
create or replace function public.nexora_create_organisation(p_name text)
returns jsonb language plpgsql security definer set search_path=public,extensions as $$
declare v_code text; v_id uuid; v_slug text;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 if length(trim(coalesce(p_name,''))) < 2 then raise exception 'Enter a company name'; end if;
 v_code := upper(encode(gen_random_bytes(5),'hex'));
 v_slug := regexp_replace(lower(trim(p_name)),'[^a-z0-9]+','-','g') || '-' || substr(gen_random_uuid()::text,1,6);
 insert into public.nexora_organisations(name,slug,enrollment_code_hash,created_by)
 values(trim(p_name),v_slug,encode(digest(v_code,'sha256'),'hex'),auth.uid()) returning id into v_id;
 insert into public.nexora_org_members(organisation_id,user_id,role) values(v_id,auth.uid(),'owner');
 return jsonb_build_object('organisation_id',v_id,'enrollment_code',v_code,'message','Organisation created. Save the enrollment code securely.');
end $$;

create or replace function public.nexora_join_organisation(p_code text)
returns jsonb language plpgsql security definer set search_path=public,extensions as $$
declare v_org public.nexora_organisations%rowtype;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into v_org from public.nexora_organisations where enrollment_code_hash=encode(digest(upper(trim(p_code)),'sha256'),'hex') limit 1;
 if v_org.id is null then raise exception 'Invalid company enrollment code'; end if;
 insert into public.nexora_org_members(organisation_id,user_id,role) values(v_org.id,auth.uid(),'member')
 on conflict(organisation_id,user_id) do nothing;
 update public.nexora_devices set organisation_id=v_org.id,managed=true where user_id=auth.uid();
 return jsonb_build_object('success',true,'organisation',v_org.name,'message','Device enrolled with this organisation.');
end $$;

revoke all on function public.nexora_create_organisation(text) from public;
revoke all on function public.nexora_join_organisation(text) from public;
grant execute on function public.nexora_create_organisation(text) to authenticated;
revoke all on function public.nexora_join_organisation(text) from public,authenticated;


-- Authorise a device enrolment using a real organisation administrator account.
-- The administrator signs in through a separate, non-persistent Supabase client;
-- this function only grants membership when that signed-in user is an org owner/admin.
create or replace function public.nexora_admin_authorize_device(
  p_code text,
  p_target_user uuid
) returns jsonb
language plpgsql
security definer
set search_path=public,extensions
as $nexora_admin$
declare
  v_org public.nexora_organisations%rowtype;
begin
  if auth.uid() is null then raise exception 'Administrator sign-in required'; end if;
  if p_target_user is null then raise exception 'Target NEXORA account is missing'; end if;
  select o.* into v_org
  from public.nexora_organisations o
  join public.nexora_org_members m on m.organisation_id=o.id
  where o.enrollment_code_hash=encode(digest(upper(trim(coalesce(p_code,''))),'sha256'),'hex')
    and m.user_id=auth.uid()
    and m.role in ('owner','admin')
  limit 1;
  if v_org.id is null then
    raise exception 'The code is invalid or this account is not an organisation administrator';
  end if;
  insert into public.nexora_org_members(organisation_id,user_id,role)
  values(v_org.id,p_target_user,'member')
  on conflict(organisation_id,user_id) do nothing;
  update public.nexora_devices
  set organisation_id=v_org.id,managed=true,device_mode='enrol'
  where user_id=p_target_user;
  return jsonb_build_object('success',true,'organisation',v_org.name,'organisation_id',v_org.id);
end;
$nexora_admin$;
revoke all on function public.nexora_admin_authorize_device(text,uuid) from public;
grant execute on function public.nexora_admin_authorize_device(text,uuid) to authenticated;

-- Private storage bucket for personal cloud files.
insert into storage.buckets(id,name,public,file_size_limit)
values('nexora-files','nexora-files',false,52428800)
on conflict(id) do nothing;

drop policy if exists "Nexora users read own objects" on storage.objects;
create policy "Nexora users read own objects" on storage.objects for select to authenticated
using(bucket_id='nexora-files' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "Nexora users upload own objects" on storage.objects;
create policy "Nexora users upload own objects" on storage.objects for insert to authenticated
with check(bucket_id='nexora-files' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "Nexora users update own objects" on storage.objects;
create policy "Nexora users update own objects" on storage.objects for update to authenticated
using(bucket_id='nexora-files' and (storage.foldername(name))[1]=auth.uid()::text)
with check(bucket_id='nexora-files' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "Nexora users delete own objects" on storage.objects;
create policy "Nexora users delete own objects" on storage.objects for delete to authenticated
using(bucket_id='nexora-files' and (storage.foldername(name))[1]=auth.uid()::text);

-- A profile is created automatically when a new Supabase Auth account is registered.
create or replace function public.nexora_handle_new_user()
returns trigger language plpgsql security definer set search_path=public as $$
begin
 insert into public.nexora_profiles(user_id,display_name) values(new.id,coalesce(new.raw_user_meta_data->>'display_name',split_part(new.email,'@',1)))
 on conflict(user_id) do nothing;
 return new;
end $$;
drop trigger if exists nexora_auth_user_created on auth.users;
create trigger nexora_auth_user_created after insert on auth.users for each row execute procedure public.nexora_handle_new_user();

 
-- Compatibility and application-server hardening.
-- Safe to run on existing projects: adds missing columns without deleting user data.
alter table public.nexora_devices add column if not exists organisation_id uuid references public.nexora_organisations(id) on delete set null;
alter table public.nexora_devices add column if not exists device_name text not null default 'NEXORA device';
alter table public.nexora_devices add column if not exists device_mode text not null default 'personal';
alter table public.nexora_devices add column if not exists device_key text;
alter table public.nexora_devices add column if not exists managed boolean not null default false;
alter table public.nexora_devices add column if not exists is_kiosk boolean not null default false;
alter table public.nexora_devices add column if not exists last_seen_at timestamptz not null default now();

alter table public.nexora_apps add column if not exists description text not null default '';
alter table public.nexora_apps add column if not exists icon text not null default 'apps';
alter table public.nexora_apps add column if not exists category text not null default 'NEXORA app';
alter table public.nexora_apps add column if not exists version text not null default '1.0.0';
alter table public.nexora_apps add column if not exists html_content text not null default '';
alter table public.nexora_apps add column if not exists visibility text not null default 'private';
alter table public.nexora_apps add column if not exists updated_at timestamptz not null default now();

create index if not exists nexora_apps_public_created_idx on public.nexora_apps(visibility,created_at desc);
create index if not exists nexora_installs_user_idx on public.nexora_app_installs(user_id,installed_at desc);

-- Authenticated app creation/update endpoint implemented as a database RPC.
-- The caller can only save apps owned by their own signed-in account.
create or replace function public.nexora_save_app(
  p_name text,
  p_slug text,
  p_description text,
  p_icon text,
  p_html_content text,
  p_visibility text default 'private'
) returns public.nexora_apps
language plpgsql
security invoker
set search_path=public,extensions
as $nexora_save$
declare v_app public.nexora_apps;
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  if length(trim(coalesce(p_name,''))) < 2 or length(p_name) > 48 then raise exception 'App name must be between 2 and 48 characters'; end if;
  if p_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then raise exception 'Invalid app address'; end if;
  if length(coalesce(p_html_content,'')) < 1 or length(p_html_content) > 200000 then raise exception 'App HTML must be between 1 byte and 200 KB'; end if;
  if p_visibility not in ('private','public') then raise exception 'Invalid app visibility'; end if;
  insert into public.nexora_apps(owner_id,name,slug,description,icon,html_content,visibility,version,updated_at)
  values(auth.uid(),trim(p_name),p_slug,coalesce(p_description,''),coalesce(nullif(p_icon,''),'apps'),p_html_content,p_visibility,'1.0.0',now())
  on conflict(owner_id,slug) do update set
    name=excluded.name,
    description=excluded.description,
    icon=excluded.icon,
    html_content=excluded.html_content,
    visibility=excluded.visibility,
    updated_at=now()
  returning * into v_app;
  return v_app;
end;
$nexora_save$;
revoke all on function public.nexora_save_app(text,text,text,text,text,text) from public;
grant execute on function public.nexora_save_app(text,text,text,text,text,text) to authenticated;

create or replace function public.nexora_install_app(p_app_id uuid)
returns jsonb
language plpgsql
security invoker
set search_path=public
as $nexora_install$
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  if not exists(select 1 from public.nexora_apps where id=p_app_id and (visibility='public' or owner_id=auth.uid())) then
    raise exception 'This app is not available to your account';
  end if;
  insert into public.nexora_app_installs(user_id,app_id)
  values(auth.uid(),p_app_id) on conflict(user_id,app_id) do nothing;
  return jsonb_build_object('success',true,'app_id',p_app_id);
end;
$nexora_install$;
revoke all on function public.nexora_install_app(uuid) from public;
grant execute on function public.nexora_install_app(uuid) to authenticated;

create or replace function public.nexora_uninstall_app(p_app_id uuid)
returns jsonb
language plpgsql
security invoker
set search_path=public
as $nexora_uninstall$
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  delete from public.nexora_app_installs where user_id=auth.uid() and app_id=p_app_id;
  return jsonb_build_object('success',true,'app_id',p_app_id);
end;
$nexora_uninstall$;
revoke all on function public.nexora_uninstall_app(uuid) from public;
grant execute on function public.nexora_uninstall_app(uuid) to authenticated;

-- Keep device activity current when the signed-in computer opens the desktop.
create or replace function public.nexora_touch_device(p_device_key text)
returns jsonb
language plpgsql
security invoker
set search_path=public
as $nexora_touch$
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  update public.nexora_devices set last_seen_at=now()
  where user_id=auth.uid() and device_key=p_device_key;
  return jsonb_build_object('success',true);
end;
$nexora_touch$;
revoke all on function public.nexora_touch_device(text) from public;
grant execute on function public.nexora_touch_device(text) to authenticated;


-- Hierarchical folders for the NEXORA Files app.
alter table public.nexora_files add column if not exists parent_id uuid references public.nexora_files(id) on delete cascade;
create index if not exists nexora_files_parent_idx on public.nexora_files(user_id,parent_id,name);
