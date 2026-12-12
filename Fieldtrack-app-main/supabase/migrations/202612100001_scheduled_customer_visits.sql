create table if not exists public.customer_visit_schedules (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  distributor_id uuid not null references public.distributors (id) on delete restrict,
  distributor_name text not null,
  scheduled_at timestamptz not null,
  location_name text not null,
  location_address text not null default '',
  location_latitude double precision not null,
  location_longitude double precision not null,
  purpose text not null,
  remarks text not null default '',
  status text not null default 'scheduled'
    check (status in ('scheduled', 'started', 'cancelled')),
  started_visit_id uuid references public.customer_visits (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint customer_visit_schedules_location_coordinates_valid check (
    location_latitude between -90 and 90
    and location_longitude between -180 and 180
  )
);

create index if not exists customer_visit_schedules_user_upcoming_idx
  on public.customer_visit_schedules (user_id, scheduled_at)
  where status = 'scheduled';

alter table public.customer_visit_schedules enable row level security;

drop policy if exists "customer visit schedules select own"
  on public.customer_visit_schedules;
create policy "customer visit schedules select own"
  on public.customer_visit_schedules
  for select using (auth.uid() = user_id);

drop policy if exists "customer visit schedules insert own"
  on public.customer_visit_schedules;
create policy "customer visit schedules insert own"
  on public.customer_visit_schedules
  for insert with check (auth.uid() = user_id);

drop policy if exists "customer visit schedules update own"
  on public.customer_visit_schedules;
create policy "customer visit schedules update own"
  on public.customer_visit_schedules
  for update using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "customer visit schedules delete own"
  on public.customer_visit_schedules;
create policy "customer visit schedules delete own"
  on public.customer_visit_schedules
  for delete using (auth.uid() = user_id);

grant select, insert, update, delete
  on public.customer_visit_schedules to authenticated;

create or replace function public.guard_fieldtrack_customer_visit_schedule()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  distributor_owner uuid;
begin
  if new.user_id <> auth.uid() then
    raise exception 'Visit schedules can only be saved for the signed-in employee.';
  end if;

  select user_id into distributor_owner
    from public.distributors
    where id = new.distributor_id;
  if not found or distributor_owner <> new.user_id then
    raise exception 'Customer not found.';
  end if;

  if tg_op = 'UPDATE' then
    if new.user_id is distinct from old.user_id
      or new.distributor_id is distinct from old.distributor_id
      or new.distributor_name is distinct from old.distributor_name
      or new.scheduled_at is distinct from old.scheduled_at
      or new.location_name is distinct from old.location_name
      or new.location_address is distinct from old.location_address
      or new.location_latitude is distinct from old.location_latitude
      or new.location_longitude is distinct from old.location_longitude
      or new.purpose is distinct from old.purpose
      or new.remarks is distinct from old.remarks
      or (
        new.started_visit_id is distinct from old.started_visit_id
        and not (
          old.status = 'scheduled'
          and new.status = 'started'
          and old.started_visit_id is null
          and new.started_visit_id is not null
        )
      ) then
      raise exception 'Saved visit schedule details cannot be changed.';
    end if;
    if old.status <> 'scheduled' or new.status not in ('started', 'cancelled') then
      raise exception 'This visit schedule is no longer available.';
    end if;
    new.updated_at := now();
  end if;
  return new;
end;
$$;

drop trigger if exists customer_visit_schedule_guard
  on public.customer_visit_schedules;
create trigger customer_visit_schedule_guard
  before insert or update on public.customer_visit_schedules
  for each row execute function public.guard_fieldtrack_customer_visit_schedule();

create or replace function public.start_scheduled_customer_visit(
  p_schedule_id uuid,
  p_attendance_id uuid,
  p_check_in_lat double precision,
  p_check_in_lng double precision,
  p_from_place_name text,
  p_from_place_address text,
  p_from_place_latitude double precision,
  p_from_place_longitude double precision,
  p_site_photo_path text
)
returns setof public.customer_visits
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
declare
  current_user_id uuid := auth.uid();
  scheduled_visit public.customer_visit_schedules%rowtype;
  attendance_row public.attendance%rowtype;
  active_visit public.customer_visits%rowtype;
  visit_row public.customer_visits%rowtype;
  visit_count integer;
begin
  if current_user_id is null then
    raise exception 'Not signed in.';
  end if;

  if p_check_in_lat is null or p_check_in_lng is null
    or p_check_in_lat not between -90 and 90
    or p_check_in_lng not between -180 and 180
    or p_from_place_latitude is null or p_from_place_longitude is null
    or p_from_place_latitude not between -90 and 90
    or p_from_place_longitude not between -180 and 180 then
    raise exception 'A valid GPS location is required to start this visit.';
  end if;

  select * into scheduled_visit
    from public.customer_visit_schedules
    where id = p_schedule_id
      and user_id = current_user_id
      and status = 'scheduled'
    for update;
  if not found then
    raise exception 'This visit is no longer scheduled.';
  end if;

  select * into attendance_row
    from public.attendance
    where id = p_attendance_id
      and user_id = current_user_id
    for update;
  if not found
    or not attendance_row.is_daily_record
    or attendance_row.attendance_status <> 'present'
    or attendance_row.work_date <> (now() at time zone 'Asia/Kolkata')::date
    or attendance_row.check_in is null
    or attendance_row.check_out is not null then
    raise exception 'Check in to Present attendance before starting a customer visit.';
  end if;

  select * into active_visit
    from public.customer_visits
    where attendance_id = p_attendance_id
      and user_id = current_user_id
      and check_out is null
    limit 1
    for update;
  if found then
    raise exception 'Finish the open visit before starting another.';
  end if;

  select count(*) into visit_count
    from public.customer_visits
    where attendance_id = p_attendance_id;
  if visit_count >= 5 then
    raise exception 'Daily visit limit reached (max 5).';
  end if;

  insert into public.customer_visits (
    user_id,
    attendance_id,
    distributor_id,
    distributor_name,
    from_place_name,
    from_place_address,
    from_place_latitude,
    from_place_longitude,
    to_place_name,
    to_place_address,
    to_place_latitude,
    to_place_longitude,
    check_in_lat,
    check_in_lng,
    site_photo_path,
    purpose,
    remarks
  ) values (
    current_user_id,
    p_attendance_id,
    scheduled_visit.distributor_id,
    scheduled_visit.distributor_name,
    btrim(p_from_place_name),
    btrim(p_from_place_address),
    p_from_place_latitude,
    p_from_place_longitude,
    scheduled_visit.location_name,
    scheduled_visit.location_address,
    scheduled_visit.location_latitude,
    scheduled_visit.location_longitude,
    p_check_in_lat,
    p_check_in_lng,
    p_site_photo_path,
    scheduled_visit.purpose,
    scheduled_visit.remarks
  )
  returning * into visit_row;

  update public.customer_visit_schedules
    set status = 'started', started_visit_id = visit_row.id
    where id = scheduled_visit.id
      and user_id = current_user_id;

  return next visit_row;
end;
$$;

grant execute on function public.start_scheduled_customer_visit(
  uuid, uuid, double precision, double precision, text, text,
  double precision, double precision, text
) to authenticated;

notify pgrst, 'reload schema';
