-- FieldTrack employee portal
-- Run this in the Supabase SQL editor (Dashboard → SQL → New query).
-- Then enable Email auth. For instant sign-in during development, turn off
-- "Confirm email" under Authentication → Providers → Email.

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null default '',
  email text not null default '',
  phone text not null default '',
  department text not null default 'Field Operations',
  designation text not null default 'Field Executive',
  employee_code text not null default '',
  city text not null default '',
  manager text not null default '',
  updated_at timestamptz not null default now()
);

create table if not exists public.attendance (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  work_date date not null,
  check_in timestamptz,
  check_out timestamptz,
  check_in_lat double precision,
  check_in_lng double precision,
  check_in_photo text not null default '',
  check_out_lat double precision,
  check_out_lng double precision,
  work_minutes integer,
  checkout_photos text[] not null default '{}',
  created_at timestamptz not null default now()
);

-- A previous attendance table may exist without employee ownership. Add the
-- nullable link and date without guessing historical ownership or dates.
alter table public.attendance
  add column if not exists user_id uuid references auth.users (id) on delete cascade,
  add column if not exists work_date date,
  add column if not exists check_in timestamptz,
  add column if not exists check_out timestamptz,
  add column if not exists check_in_lat double precision,
  add column if not exists check_in_lng double precision,
  add column if not exists check_in_photo text not null default '',
  add column if not exists check_out_lat double precision,
  add column if not exists check_out_lng double precision,
  add column if not exists work_minutes integer,
  add column if not exists checkout_photos text[] not null default '{}',
  add column if not exists created_at timestamptz not null default now();

do $$
begin
  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'attendance'
      and column_name = 'date'
  ) and exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'attendance'
      and column_name = 'work_date'
  ) then
    execute $ddl$
      create or replace function public.sync_legacy_attendance_date()
      returns trigger
      language plpgsql
      set search_path = public, pg_temp
      as $body$
      begin
        if new.work_date is not null then
          new.date := new.work_date;
        end if;
        return new;
      end;
      $body$;
    $ddl$;

    execute 'drop trigger if exists attendance_legacy_date_sync on public.attendance';
    execute $ddl$
      create trigger attendance_legacy_date_sync
      before insert or update of work_date on public.attendance
      for each row
      execute function public.sync_legacy_attendance_date()
    $ddl$;
  end if;
end;
$$;

create table if not exists public.locations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  lat double precision not null,
  lng double precision not null,
  label text not null default 'You are here',
  address text not null default '',
  shared_at timestamptz not null default now()
);

create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  priority text not null check (priority in ('high', 'medium', 'low')),
  status text not null default 'pending' check (status in ('pending', 'in_progress', 'completed')),
  due_date date not null default current_date,
  notes text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  summary text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.leave_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  leave_type text not null,
  start_date date not null,
  end_date date not null,
  reason text not null default '',
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected', 'cancelled')),
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  body text not null default '',
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.notifications
  add column if not exists user_id uuid references auth.users (id) on delete cascade,
  add column if not exists body text not null default '';

create index if not exists attendance_user_idx on public.attendance (user_id, work_date desc);
create unique index if not exists attendance_one_open_shift_per_day
  on public.attendance (user_id, work_date)
  where check_in is not null and check_out is null;
create index if not exists locations_user_idx on public.locations (user_id, shared_at desc);
create index if not exists tasks_user_idx on public.tasks (user_id, created_at desc);
create index if not exists notifications_user_idx on public.notifications (user_id, created_at desc);

alter table public.profiles enable row level security;
alter table public.attendance enable row level security;
alter table public.locations enable row level security;
alter table public.tasks enable row level security;
alter table public.reports enable row level security;
alter table public.leave_requests enable row level security;
alter table public.notifications enable row level security;

drop policy if exists "profiles select own" on public.profiles;
drop policy if exists "profiles insert own" on public.profiles;
drop policy if exists "profiles update own" on public.profiles;
drop policy if exists "attendance select own" on public.attendance;
drop policy if exists "attendance insert own" on public.attendance;
drop policy if exists "attendance update own" on public.attendance;
drop policy if exists "attendance delete own" on public.attendance;
drop policy if exists "locations select own" on public.locations;
drop policy if exists "locations insert own" on public.locations;
drop policy if exists "tasks select own" on public.tasks;
drop policy if exists "tasks insert own" on public.tasks;
drop policy if exists "tasks update own" on public.tasks;
drop policy if exists "reports select own" on public.reports;
drop policy if exists "reports insert own" on public.reports;
drop policy if exists "leave select own" on public.leave_requests;
drop policy if exists "leave insert own" on public.leave_requests;
drop policy if exists "leave update own" on public.leave_requests;
drop policy if exists "notes select own" on public.notifications;
drop policy if exists "notes insert own" on public.notifications;
drop policy if exists "notes update own" on public.notifications;

create policy "profiles select own" on public.profiles for select using (auth.uid() = id);
create policy "profiles insert own" on public.profiles for insert with check (auth.uid() = id);
create policy "profiles update own" on public.profiles for update using (auth.uid() = id);

create policy "attendance select own" on public.attendance for select using (auth.uid() = user_id);
create policy "attendance insert own" on public.attendance for insert with check (auth.uid() = user_id);
create policy "attendance update own" on public.attendance for update using (auth.uid() = user_id);
create policy "attendance delete own" on public.attendance for delete using (auth.uid() = user_id);

create policy "locations select own" on public.locations for select using (auth.uid() = user_id);
create policy "locations insert own" on public.locations for insert with check (auth.uid() = user_id);

create policy "tasks select own" on public.tasks for select using (auth.uid() = user_id);
create policy "tasks insert own" on public.tasks for insert with check (auth.uid() = user_id);
create policy "tasks update own" on public.tasks for update using (auth.uid() = user_id);

create policy "reports select own" on public.reports for select using (auth.uid() = user_id);
create policy "reports insert own" on public.reports for insert with check (auth.uid() = user_id);

create policy "leave select own" on public.leave_requests for select using (auth.uid() = user_id);
create policy "leave insert own" on public.leave_requests for insert with check (auth.uid() = user_id);
create policy "leave update own" on public.leave_requests for update using (auth.uid() = user_id);

create policy "notes select own" on public.notifications for select using (auth.uid() = user_id);
create policy "notes insert own" on public.notifications for insert with check (auth.uid() = user_id);
create policy "notes update own" on public.notifications for update using (auth.uid() = user_id);

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, email, employee_code)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)),
    coalesce(new.email, ''),
    'FT-' || upper(substr(replace(new.id::text, '-', ''), 1, 6))
  );
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

insert into public.profiles (id, full_name, email, employee_code)
select
  u.id,
  coalesce(nullif(u.raw_user_meta_data->>'full_name', ''), split_part(u.email, '@', 1)),
  coalesce(u.email, ''),
  'FT-' || upper(substr(replace(u.id::text, '-', ''), 1, 6))
from auth.users u
on conflict (id) do nothing;

-- Safe to re-run on an existing FieldTrack project.
alter table public.attendance drop constraint if exists attendance_user_id_work_date_key;
alter table public.attendance add column if not exists checkout_photos text[] not null default '{}';
alter table public.attendance add column if not exists check_in_photo text not null default '';
alter table public.profiles add column if not exists joining_date date default current_date;
alter table public.profiles add column if not exists avatar_url text not null default '';
alter table public.profiles add column if not exists location_sharing boolean not null default true;
alter table public.profiles add column if not exists notify_tasks boolean not null default true;
alter table public.profiles add column if not exists notify_leave boolean not null default true;
alter table public.profiles add column if not exists notify_attendance boolean not null default true;

alter table public.reports add column if not exists completed text not null default '';
alter table public.reports add column if not exists pending_work text not null default '';
alter table public.reports add column if not exists remarks text not null default '';
alter table public.reports add column if not exists attachment_name text not null default '';
alter table public.reports add column if not exists attachment_url text not null default '';

alter table public.notifications add column if not exists kind text not null default 'general';

insert into storage.buckets (id, name, public)
values ('fieldtrack', 'fieldtrack', true)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public)
values ('fieldtrack-selfies', 'fieldtrack-selfies', false)
on conflict (id) do update set public = false;

drop policy if exists "fieldtrack selfies read own" on storage.objects;
drop policy if exists "fieldtrack selfies insert own" on storage.objects;
create policy "fieldtrack selfies read own" on storage.objects for select using (
  bucket_id = 'fieldtrack-selfies'
  and auth.uid()::text = (storage.foldername(name))[1]
);
create policy "fieldtrack selfies insert own" on storage.objects for insert with check (
  bucket_id = 'fieldtrack-selfies'
  and auth.uid()::text = (storage.foldername(name))[1]
);

drop policy if exists "fieldtrack read" on storage.objects;
drop policy if exists "fieldtrack insert own" on storage.objects;
create policy "fieldtrack read" on storage.objects for select using (bucket_id = 'fieldtrack');
create policy "fieldtrack insert own" on storage.objects for insert with check (
  bucket_id = 'fieldtrack'
  and auth.uid()::text = (storage.foldername(name))[1]
);

-- Daily field workflow. Existing attendance rows stay intact and are treated as legacy history.
alter table public.attendance add column if not exists is_daily_record boolean not null default false;
alter table public.attendance add column if not exists attendance_status text not null default 'present';
alter table public.attendance add column if not exists work_type text;
alter table public.attendance add column if not exists working_area text;
alter table public.attendance add column if not exists travel_mode text;
alter table public.attendance add column if not exists day_remarks text not null default '';

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'attendance_status_valid'
      and conrelid = 'public.attendance'::regclass
  ) then
    alter table public.attendance add constraint attendance_status_valid
      check (attendance_status in ('present', 'leave', 'weekly_off'));
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'attendance_work_type_valid'
      and conrelid = 'public.attendance'::regclass
  ) then
    alter table public.attendance add constraint attendance_work_type_valid
      check (work_type is null or work_type in ('field_work', 'office_sitting', 'both'));
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'attendance_working_area_valid'
      and conrelid = 'public.attendance'::regclass
  ) then
    alter table public.attendance add constraint attendance_working_area_valid
      check (working_area is null or working_area in ('city', 'ex_city', 'tour'));
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'attendance_travel_mode_valid'
      and conrelid = 'public.attendance'::regclass
  ) then
    alter table public.attendance add constraint attendance_travel_mode_valid
      check (travel_mode is null or travel_mode in ('private', 'public'));
  end if;
end $$;

create unique index if not exists attendance_daily_employee_date
  on public.attendance (user_id, work_date)
  where is_daily_record = true;

create table if not exists public.distributors (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  distributor_code text not null,
  name text not null,
  profile_image text not null default '',
  mobile text not null,
  landline text not null default '',
  address text not null,
  city text not null,
  email text not null default '',
  additional_info text not null default '',
  last_visited_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint distributors_user_code_unique unique (user_id, distributor_code)
);

create table if not exists public.customer_visits (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  attendance_id uuid not null references public.attendance (id) on delete cascade,
  distributor_id uuid not null references public.distributors (id) on delete restrict,
  distributor_name text not null,
  check_in timestamptz not null default now(),
  check_out timestamptz,
  check_in_lat double precision,
  check_in_lng double precision,
  check_out_lat double precision,
  check_out_lng double precision,
  duration_minutes integer,
  remarks text not null default '',
  site_photo_path text,
  visit_type text not null default 'Demo',
  purpose text not null default 'Product Demo',
  lead_id uuid,
  document_paths text[] not null default '{}',
  completion_photo_paths text[] not null default '{}',
  feedback text,
  revisit_date date,
  meeting_time time,
  created_at timestamptz not null default now(),
  constraint customer_visits_feedback_valid check (
    feedback is null or feedback in (
      'good', 'average', 'poor', 'successful', 'follow-up', 'not interested', 'other'
    )
  ),
  constraint customer_visits_duration_nonnegative check (duration_minutes is null or duration_minutes >= 0),
  constraint customer_visits_revisit_pair check ((revisit_date is null) = (meeting_time is null))
);

create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  attendance_id uuid not null references public.attendance (id) on delete cascade,
  expense_date date not null,
  category text not null check (category in ('travel', 'food', 'fuel', 'parking', 'toll', 'other')),
  travel_mode text check (travel_mode is null or travel_mode in ('private', 'public')),
  start_location text not null default '',
  destination text not null default '',
  kilometers numeric(10, 2) not null default 0 check (kilometers >= 0),
  rate_per_km numeric(10, 2) not null default 0 check (rate_per_km >= 0),
  amount numeric(12, 2) not null check (amount > 0),
  description text not null,
  receipt_url text not null default '',
  receipt_name text not null default '',
  approval_status text not null default 'pending'
    check (approval_status in ('pending', 'approved', 'rejected')),
  created_at timestamptz not null default now()
);

create table if not exists public.ad_hoc_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  attendance_id uuid not null references public.attendance (id) on delete cascade,
  visit_id uuid not null references public.customer_visits (id) on delete cascade,
  distributor_id uuid not null references public.distributors (id) on delete restrict,
  item_name text not null,
  quantity numeric(12, 3) not null check (quantity > 0),
  unit text not null,
  notes text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.quotations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  customer_name text not null check (length(btrim(customer_name)) > 0),
  title text not null check (length(btrim(title)) > 0),
  line_items jsonb not null
    check (jsonb_typeof(line_items) = 'array' and jsonb_array_length(line_items) > 0),
  total numeric(12, 2) not null check (total >= 0),
  status text not null default 'draft'
    check (status in ('draft', 'sent', 'accepted', 'rejected')),
  created_at timestamptz not null default now()
);

create index if not exists distributors_user_name_idx on public.distributors (user_id, name);
create index if not exists visits_user_attendance_idx on public.customer_visits (user_id, attendance_id, created_at);
create unique index if not exists visits_one_active_per_attendance
  on public.customer_visits (attendance_id)
  where check_out is null;
create index if not exists expenses_user_date_idx on public.expenses (user_id, expense_date desc);
create index if not exists adhoc_orders_user_attendance_idx on public.ad_hoc_orders (user_id, attendance_id, created_at desc);
create index if not exists quotations_user_created_idx on public.quotations (user_id, created_at desc);

alter table public.distributors enable row level security;
alter table public.customer_visits enable row level security;
alter table public.expenses enable row level security;
alter table public.ad_hoc_orders enable row level security;
alter table public.quotations enable row level security;

drop policy if exists "distributors select own" on public.distributors;
drop policy if exists "distributors insert own" on public.distributors;
drop policy if exists "distributors update own" on public.distributors;
create policy "distributors select own" on public.distributors for select using (auth.uid() = user_id);
create policy "distributors insert own" on public.distributors for insert with check (auth.uid() = user_id);
create policy "distributors update own" on public.distributors for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "customer visits select own" on public.customer_visits;
drop policy if exists "customer visits insert own" on public.customer_visits;
drop policy if exists "customer visits update own" on public.customer_visits;
create policy "customer visits select own" on public.customer_visits for select using (auth.uid() = user_id);
create policy "customer visits insert own" on public.customer_visits for insert with check (auth.uid() = user_id);
create policy "customer visits update own" on public.customer_visits for update using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "expenses select own" on public.expenses;
drop policy if exists "expenses insert own" on public.expenses;
create policy "expenses select own" on public.expenses for select using (auth.uid() = user_id);
create policy "expenses insert own" on public.expenses for insert with check (auth.uid() = user_id);

drop policy if exists "ad hoc orders select own" on public.ad_hoc_orders;
drop policy if exists "ad hoc orders insert own" on public.ad_hoc_orders;
create policy "ad hoc orders select own" on public.ad_hoc_orders for select using (auth.uid() = user_id);
create policy "ad hoc orders insert own" on public.ad_hoc_orders for insert with check (auth.uid() = user_id);

drop policy if exists "quotations select own" on public.quotations;
drop policy if exists "quotations insert own" on public.quotations;
create policy "quotations select own" on public.quotations for select using (auth.uid() = user_id);
create policy "quotations insert own" on public.quotations for insert with check (auth.uid() = user_id);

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
    if new.attendance_status = 'present' and (new.check_in is null or new.check_in_photo = '') then
      raise exception 'Present attendance requires a check-in and selfie.';
    end if;
    if new.attendance_status in ('leave', 'weekly_off') and (new.check_in is not null or new.check_out is not null) then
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

drop trigger if exists fieldtrack_daily_attendance_guard on public.attendance;
create trigger fieldtrack_daily_attendance_guard
  before insert or update on public.attendance
  for each row execute function public.guard_fieldtrack_daily_attendance();

create or replace function public.guard_fieldtrack_customer_visit()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  attendance_row public.attendance%rowtype;
  distributor_owner uuid;
  completed_visits integer;
begin
  if tg_op = 'INSERT' then
    if new.user_id <> auth.uid() then
      raise exception 'Customer visits can only be recorded for the signed-in employee.';
    end if;
    select * into attendance_row
      from public.attendance
      where id = new.attendance_id
      for update;
    if not found or attendance_row.user_id <> new.user_id then
      raise exception 'Attendance record not found.';
    end if;
    if not attendance_row.is_daily_record
      or attendance_row.attendance_status <> 'present'
      or attendance_row.check_in is null
      or attendance_row.check_out is not null then
      raise exception 'Mark Present attendance before starting a customer visit.';
    end if;
    if new.check_in_lat is null or new.check_in_lng is null
      or new.check_in_lat not between -90 and 90
      or new.check_in_lng not between -180 and 180 then
      raise exception 'A valid GPS location is required for visit check-in.';
    end if;
    select user_id into distributor_owner
      from public.distributors
      where id = new.distributor_id;
    if not found or distributor_owner <> new.user_id then
      raise exception 'Distributor not found.';
    end if;
    select count(*) into completed_visits
      from public.customer_visits
      where attendance_id = new.attendance_id;
    if completed_visits >= 5 then
      raise exception 'Daily visit limit reached';
    end if;
  elsif tg_op = 'UPDATE' then
    if new.user_id is distinct from old.user_id
      or new.attendance_id is distinct from old.attendance_id
      or new.distributor_id is distinct from old.distributor_id
      or new.distributor_name is distinct from old.distributor_name
      or new.check_in is distinct from old.check_in
      or new.check_in_lat is distinct from old.check_in_lat
      or new.check_in_lng is distinct from old.check_in_lng then
      raise exception 'Customer visit check-in details cannot be changed.';
    end if;
    if old.check_out is not null then
      raise exception 'This customer visit is already checked out.';
    end if;
    if new.check_out is null then
      if new.check_out_lat is distinct from old.check_out_lat
        or new.check_out_lng is distinct from old.check_out_lng
        or new.duration_minutes is distinct from old.duration_minutes then
        raise exception 'Only visit details can be changed before check-out.';
      end if;
    else
      if new.check_out_lat is null or new.check_out_lng is null
        or new.check_out_lat not between -90 and 90
        or new.check_out_lng not between -180 and 180 then
        raise exception 'A valid GPS location is required for visit check-out.';
      end if;
      new.duration_minutes := greatest(
        1,
        round(extract(epoch from (new.check_out - old.check_in)) / 60)::integer
      );
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists fieldtrack_customer_visit_guard on public.customer_visits;
create trigger fieldtrack_customer_visit_guard
  before insert or update on public.customer_visits
  for each row execute function public.guard_fieldtrack_customer_visit();

create or replace function public.update_distributor_last_visited()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if old.check_out is null and new.check_out is not null then
    update public.distributors
      set last_visited_at = new.check_out, updated_at = new.check_out
      where id = new.distributor_id and user_id = new.user_id;
  end if;
  return new;
end;
$$;

drop trigger if exists fieldtrack_update_distributor_last_visited on public.customer_visits;
create trigger fieldtrack_update_distributor_last_visited
  after update of check_out on public.customer_visits
  for each row execute function public.update_distributor_last_visited();

create or replace function public.guard_fieldtrack_expense()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  attendance_row public.attendance%rowtype;
begin
  if new.user_id <> auth.uid() then
    raise exception 'Expenses can only be recorded for the signed-in employee.';
  end if;
  select * into attendance_row
    from public.attendance
    where id = new.attendance_id
    for key share;
  if not found
    or attendance_row.user_id <> new.user_id
    or not attendance_row.is_daily_record
    or attendance_row.attendance_status <> 'present'
    or attendance_row.check_in is null
    or attendance_row.work_date <> new.expense_date then
    raise exception 'An expense needs a Present attendance record for that date.';
  end if;
  if new.category = 'travel' then
    if new.travel_mode is null or new.kilometers <= 0 or new.rate_per_km <= 0
      or new.start_location = '' or new.destination = '' then
      raise exception 'Travel expenses need a travel mode, route, kilometres, and rate.';
    end if;
    new.amount := round(new.kilometers * new.rate_per_km, 2);
  else
    if new.amount <= 0 then
      raise exception 'Additional expenses must be greater than zero.';
    end if;
    new.travel_mode := null;
    new.start_location := '';
    new.destination := '';
    new.kilometers := 0;
    new.rate_per_km := 0;
  end if;
  return new;
end;
$$;

drop trigger if exists fieldtrack_expense_guard on public.expenses;
create trigger fieldtrack_expense_guard
  before insert on public.expenses
  for each row execute function public.guard_fieldtrack_expense();

create or replace function public.guard_fieldtrack_ad_hoc_order()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  attendance_row public.attendance%rowtype;
  visit_row public.customer_visits%rowtype;
  distributor_owner uuid;
begin
  if new.user_id <> auth.uid() then
    raise exception 'Orders can only be recorded for the signed-in employee.';
  end if;
  select * into attendance_row
    from public.attendance
    where id = new.attendance_id
    for update;
  if not found
    or attendance_row.user_id <> new.user_id
    or not attendance_row.is_daily_record
    or attendance_row.attendance_status <> 'present'
    or attendance_row.check_in is null
    or attendance_row.check_out is not null then
    raise exception 'An active Present attendance record is required for an order.';
  end if;
  select * into visit_row
    from public.customer_visits
    where id = new.visit_id;
  if not found
    or visit_row.user_id <> new.user_id
    or visit_row.attendance_id <> new.attendance_id
    or visit_row.distributor_id <> new.distributor_id
    or visit_row.check_out is not null then
    raise exception 'Start this customer visit before adding an ad-hoc order.';
  end if;
  select user_id into distributor_owner from public.distributors where id = new.distributor_id;
  if not found or distributor_owner <> new.user_id then
    raise exception 'Distributor not found.';
  end if;
  return new;
end;
$$;

drop trigger if exists fieldtrack_ad_hoc_order_guard on public.ad_hoc_orders;
create trigger fieldtrack_ad_hoc_order_guard
  before insert on public.ad_hoc_orders
  for each row execute function public.guard_fieldtrack_ad_hoc_order();

grant select on public.profiles to authenticated;
grant update (location_sharing) on public.profiles to authenticated;
grant select, insert on public.attendance to authenticated;
grant update (check_out, check_out_lat, check_out_lng)
  on public.attendance to authenticated;
grant select, insert on public.locations to authenticated;
grant select, insert, update (status) on public.tasks to authenticated;
grant select, insert on public.reports to authenticated;
grant select, insert on public.leave_requests to authenticated;
grant select, update (is_read) on public.notifications to authenticated;
grant select, insert, update on public.distributors to authenticated;
grant select, insert on public.customer_visits to authenticated;
grant update (
  check_out,
  check_out_lat,
  check_out_lng,
  remarks,
  feedback,
  site_photo_path,
  visit_type,
  purpose,
  lead_id,
  document_paths
) on public.customer_visits to authenticated;
grant select on public.expenses to authenticated;
grant insert (
  user_id,
  attendance_id,
  expense_date,
  category,
  travel_mode,
  start_location,
  destination,
  kilometers,
  rate_per_km,
  amount,
  description,
  receipt_url
) on public.expenses to authenticated;
grant select, insert on public.ad_hoc_orders to authenticated;
grant select on public.quotations to authenticated;
grant insert (user_id, customer_name, title, line_items, total)
  on public.quotations to authenticated;

notify pgrst, 'reload schema';
