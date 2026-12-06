-- FieldTrack face recognition (additive only).
-- Decisions: B1 (face OR selfie for Present), D1 (1:1 self templates).
-- Do not recreate existing attendance uniqueness; only add nullable columns + face tables.

-- ---------------------------------------------------------------------------
-- Attendance face attestation columns (nullable / non-breaking)
-- ---------------------------------------------------------------------------
alter table public.attendance
  add column if not exists face_verified_at timestamptz,
  add column if not exists face_match_distance double precision,
  add column if not exists face_verify_event_id uuid;

comment on column public.attendance.face_verified_at is
  'Set when Present check-in/out was face-verified (B1 allows this instead of selfie).';
comment on column public.attendance.face_match_distance is
  'Euclidean L2 distance of the accepted face match (lower = closer).';

-- ---------------------------------------------------------------------------
-- employee_face_profiles: one row per employee (embeddings never cross-user readable)
-- ---------------------------------------------------------------------------
create table if not exists public.employee_face_profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  embeddings jsonb not null default '[]'::jsonb,
  consent_at timestamptz not null,
  consent_version text not null,
  sample_count int not null default 0 check (sample_count >= 0),
  model_id text not null default 'face-api-recognition-net-1.7.13',
  revoke_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.employee_face_profiles is
  'Employee self-enrolled face templates (128-d face-api descriptors). RLS: own row only.';

create index if not exists employee_face_profiles_updated_at_idx
  on public.employee_face_profiles (updated_at desc);

alter table public.employee_face_profiles enable row level security;

drop policy if exists "face profiles select own" on public.employee_face_profiles;
drop policy if exists "face profiles insert own" on public.employee_face_profiles;
drop policy if exists "face profiles update own" on public.employee_face_profiles;
drop policy if exists "face profiles delete own" on public.employee_face_profiles;

-- Employees can manage only their own profile.
-- Note: client should not need to SELECT embeddings for matching (verify service uses service role).
-- SELECT is allowed for own row so the app can show enrolled/sample_count/consent without vectors
-- if a view is preferred later; keep RLS tight (own only).
create policy "face profiles select own"
  on public.employee_face_profiles for select
  using (auth.uid() = user_id);

create policy "face profiles insert own"
  on public.employee_face_profiles for insert
  with check (auth.uid() = user_id);

create policy "face profiles update own"
  on public.employee_face_profiles for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "face profiles delete own"
  on public.employee_face_profiles for delete
  using (auth.uid() = user_id);

-- ---------------------------------------------------------------------------
-- face_verification_events: audit (no embedding payloads)
-- ---------------------------------------------------------------------------
create table if not exists public.face_verification_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  purpose text not null check (purpose in ('enroll', 'check_in', 'check_out', 'add_samples')),
  success boolean not null,
  distance real,
  user_agent text,
  created_at timestamptz not null default now()
);

create index if not exists face_verification_events_user_created_idx
  on public.face_verification_events (user_id, created_at desc);

alter table public.face_verification_events enable row level security;

drop policy if exists "face events select own" on public.face_verification_events;
drop policy if exists "face events insert own" on public.face_verification_events;

create policy "face events select own"
  on public.face_verification_events for select
  using (auth.uid() = user_id);

create policy "face events insert own"
  on public.face_verification_events for insert
  with check (auth.uid() = user_id);

-- Link attendance.face_verify_event_id → events (optional FK; nullable for legacy rows)
do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'attendance_face_verify_event_id_fkey'
  ) then
    alter table public.attendance
      add constraint attendance_face_verify_event_id_fkey
      foreign key (face_verify_event_id)
      references public.face_verification_events (id)
      on delete set null;
  end if;
exception
  when undefined_table then
    null;
end $$;

-- ---------------------------------------------------------------------------
-- B1: Present requires check-in AND (selfie OR face_verified_at)
-- Preserve all other daily-attendance immutability / visit guards.
-- ---------------------------------------------------------------------------
create or replace function public.guard_fieldtrack_daily_attendance()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if tg_op = 'INSERT' and new.is_daily_record then
    if new.user_id <> auth.uid() then
      raise exception 'Attendance can only be recorded for the signed-in employee.';
    end if;
    if new.attendance_status = 'present'
       and (
         new.check_in is null
         or (
           coalesce(new.check_in_photo, '') = ''
           and new.face_verified_at is null
         )
       ) then
      raise exception 'Present attendance requires a check-in and selfie or face verification.';
    end if;
    if new.attendance_status in ('leave', 'weekly_off')
       and (new.check_in is not null or new.check_out is not null) then
      raise exception 'Leave and Weekly Off attendance cannot have shift times.';
    end if;
  elsif tg_op = 'UPDATE' and old.is_daily_record then
    if new.user_id is distinct from old.user_id
      or new.work_date is distinct from old.work_date
      or new.is_daily_record is distinct from old.is_daily_record
      or new.attendance_status is distinct from old.attendance_status
      or new.work_type is distinct from old.work_type
      or new.working_area is distinct from old.working_area
      or new.travel_mode is distinct from old.travel_mode
      or new.day_remarks is distinct from old.day_remarks
      or new.check_in is distinct from old.check_in
      or new.check_in_lat is distinct from old.check_in_lat
      or new.check_in_lng is distinct from old.check_in_lng
      or new.check_in_photo is distinct from old.check_in_photo then
      raise exception 'Daily attendance details cannot be changed after they are recorded.';
    end if;
    if old.check_out is not null then
      raise exception 'Attendance is already checked out.';
    end if;
    if new.check_out is not null and old.attendance_status <> 'present' then
      raise exception 'Only Present attendance can be checked out.';
    end if;
    if new.check_out is not null and exists (
      select 1 from public.customer_visits
      where attendance_id = old.id and check_out is null
    ) then
      raise exception 'Check out from the active customer visit before ending attendance.';
    end if;
  end if;
  return new;
end;
$$;

-- Ensure trigger still points at the updated function (idempotent)
drop trigger if exists fieldtrack_daily_attendance_guard on public.attendance;
create trigger fieldtrack_daily_attendance_guard
  before insert or update on public.attendance
  for each row execute function public.guard_fieldtrack_daily_attendance();
