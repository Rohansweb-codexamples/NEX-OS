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
create index if not exists nexora_devices_user_idx on public.nexora_devices(user_id);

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
 create policy "profile owner update" on public.nexora_profiles for update to authenticated using(id=auth.uid()) with check(id=auth.uid());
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
grant execute on function public.nexora_join_organisation(text) to authenticated;

-- Private storage bucket for personal cloud files.
insert into storage.buckets(id,name,public,file_size_limit)
values('nexora-files','nexora-files',false,52428800)
on conflict(user_id) do nothing;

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
 on conflict(id) do nothing;
 return new;
end $$;
drop trigger if exists nexora_auth_user_created on auth.users;
create trigger nexora_auth_user_created after insert on auth.users for each row execute procedure public.nexora_handle_new_user();
