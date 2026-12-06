-- Optionally geofence attendance to an assigned worksite and geofence saved
-- customer coordinates for visits. Distance checks are repeated in Postgres.

create table if not exists public.work_sites (
  id uuid primary key default gen_random_uuid(),
  name text not null check (btrim(name) <> ''),
  address text not null default '',
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles
  add column if not exists work_site_id uuid
    references public.work_sites (id) on delete set null;

alter table public.distributors
  add column if not exists latitude double precision,
  add column if not exists longitude double precision;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'distributors_coordinates_pair_valid'
      and conrelid = 'public.distributors'::regclass
  ) then
    alter table public.distributors
      add constraint distributors_coordinates_pair_valid check (
        (latitude is null and longitude is null)
        or (
          latitude is not null
          and longitude is not null
          and latitude between -90 and 90
          and longitude between -180 and 180
        )
      );
  end if;
end;
$$;

create index if not exists profiles_work_site_id_idx
  on public.profiles (work_site_id);
create index if not exists distributors_coordinates_idx
  on public.distributors (user_id, id)
  where latitude is not null and longitude is not null;

alter table public.work_sites enable row level security;

drop policy if exists "work sites read assigned or manager" on public.work_sites;
drop policy if exists "work sites manager insert" on public.work_sites;
drop policy if exists "work sites manager update" on public.work_sites;
drop policy if exists "work sites manager delete" on public.work_sites;
create policy "work sites read assigned or manager"
  on public.work_sites for select to authenticated
  using (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
    or id = (
      select p.work_site_id from public.profiles p where p.id = auth.uid()
    )
  );
create policy "work sites manager insert"
  on public.work_sites for insert to authenticated
  with check (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
  );
create policy "work sites manager update"
  on public.work_sites for update to authenticated
  using (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
  )
  with check (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
  );
create policy "work sites manager delete"
  on public.work_sites for delete to authenticated
  using (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
  );

drop policy if exists "manager profiles select all" on public.profiles;
drop policy if exists "manager profiles update" on public.profiles;
create policy "manager profiles select all"
  on public.profiles for select to authenticated
  using (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
  );
create policy "manager profiles update"
  on public.profiles for update to authenticated
  using (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
  )
  with check (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
  );

grant select, insert, update, delete on public.work_sites to authenticated;
grant update (work_site_id) on public.profiles to authenticated;
grant select, insert, update on public.distributors to authenticated;

create or replace function public.guard_fieldtrack_worksite_assignment()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  manager_access boolean := coalesce(
    auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', ''
  ) in ('manager', 'admin');
begin
  if not manager_access
    and (
      (tg_op = 'INSERT' and new.work_site_id is not null)
      or (
        tg_op = 'UPDATE'
        and new.work_site_id is distinct from old.work_site_id
      )
    ) then
    raise exception 'Only a manager can assign an employee worksite.'
      using errcode = '42501';
  end if;

  if new.work_site_id is not null and not exists (
    select 1 from public.work_sites
    where id = new.work_site_id and active
  ) then
    raise exception 'The assigned worksite does not exist or is inactive.';
  end if;

  return new;
end;
$$;

drop trigger if exists profiles_worksite_assignment_guard on public.profiles;
drop trigger if exists profiles_worksite_assignment_insert_guard on public.profiles;
drop trigger if exists profiles_worksite_assignment_update_guard on public.profiles;
create trigger profiles_worksite_assignment_insert_guard
  before insert on public.profiles
  for each row execute function public.guard_fieldtrack_worksite_assignment();
create trigger profiles_worksite_assignment_update_guard
  before update of work_site_id on public.profiles
  for each row execute function public.guard_fieldtrack_worksite_assignment();

create or replace function public.fieldtrack_distance_meters(
  p_latitude_a double precision,
  p_longitude_a double precision,
  p_latitude_b double precision,
  p_longitude_b double precision
)
returns double precision
language sql
immutable
parallel safe
set search_path = pg_catalog
as $$
  select 2.0 * 6371000.0 * asin(sqrt(least(1.0, greatest(0.0,
    power(sin(radians(p_latitude_b - p_latitude_a) / 2.0), 2)
    + cos(radians(p_latitude_a)) * cos(radians(p_latitude_b))
      * power(sin(radians(p_longitude_b - p_longitude_a) / 2.0), 2)
  ))))
$$;

revoke all on function public.fieldtrack_distance_meters(
  double precision, double precision, double precision, double precision
) from public, anon, authenticated;

create or replace function public.guard_fieldtrack_attendance_geofence()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  site_latitude double precision;
  site_longitude double precision;
  check_latitude double precision;
  check_longitude double precision;
  distance_meters double precision;
  event_label text;
  needs_check boolean := false;
begin
  if tg_op = 'INSERT' and new.is_daily_record
    and new.attendance_status = 'present' then
    needs_check := true;
    check_latitude := new.check_in_lat;
    check_longitude := new.check_in_lng;
    event_label := 'check-in';
  elsif tg_op = 'UPDATE' and new.check_out is not null
    and new.check_out is distinct from old.check_out then
    needs_check := true;
    check_latitude := new.check_out_lat;
    check_longitude := new.check_out_lng;
    event_label := 'check-out';
  end if;

  if not needs_check then
    return new;
  end if;

  if check_latitude is null or check_longitude is null
    or check_latitude not between -90 and 90
    or check_longitude not between -180 and 180 then
    raise exception 'A valid GPS location is required for %.', event_label;
  end if;

  select s.latitude, s.longitude
    into site_latitude, site_longitude
  from public.profiles p
  join public.work_sites s on s.id = p.work_site_id and s.active
  where p.id = new.user_id;

  if not found then
    return new; 
  end if;

  distance_meters := public.fieldtrack_distance_meters(
    check_latitude, check_longitude, site_latitude, site_longitude
  );
  if distance_meters > 50 then
    raise exception 'You are % metres from your assigned worksite. Attendance is allowed only within 50 metres.',
      round(distance_meters)::integer;
  end if;

  return new;
end;
$$;

drop trigger if exists attendance_worksite_geofence_insert_guard on public.attendance;
drop trigger if exists attendance_worksite_geofence_update_guard on public.attendance;
create trigger attendance_worksite_geofence_insert_guard
  before insert on public.attendance
  for each row execute function public.guard_fieldtrack_attendance_geofence();
create trigger attendance_worksite_geofence_update_guard
  before update of check_out, check_out_lat, check_out_lng
  on public.attendance
  for each row execute function public.guard_fieldtrack_attendance_geofence();

create or replace function public.guard_fieldtrack_visit_geofence()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  customer_latitude double precision;
  customer_longitude double precision;
  check_latitude double precision;
  check_longitude double precision;
  distance_meters double precision;
  event_label text;
begin
  if tg_op = 'INSERT' then
    if not exists (
      select 1 from public.attendance a
      where a.id = new.attendance_id
        and a.user_id = new.user_id
        and a.is_daily_record
        and a.attendance_status = 'present'
        and a.work_date = (now() at time zone 'Asia/Kolkata')::date
        and a.check_in is not null
        and a.check_out is null
    ) then
      raise exception 'An active Present attendance record is required for a customer visit.';
    end if;

    perform pg_advisory_xact_lock(hashtext(new.attendance_id::text));
    if (
      select count(*) from public.customer_visits v
      where v.attendance_id = new.attendance_id
    ) >= 5 then
      raise exception 'Daily visit limit reached (maximum 5 visits).';
    end if;

    event_label := 'visit check-in';
    check_latitude := new.check_in_lat;
    check_longitude := new.check_in_lng;
  else
    if old.check_out is not null and (
      new.check_out is distinct from old.check_out
      or new.check_out_lat is distinct from old.check_out_lat
      or new.check_out_lng is distinct from old.check_out_lng
    ) then
      raise exception 'A completed customer visit cannot be changed.';
    end if;
    if new.user_id is distinct from old.user_id
      or new.attendance_id is distinct from old.attendance_id
      or new.distributor_id is distinct from old.distributor_id
      or new.check_in is distinct from old.check_in
      or new.check_in_lat is distinct from old.check_in_lat
      or new.check_in_lng is distinct from old.check_in_lng then
      raise exception 'Customer visit ownership, target, and check-in details cannot be changed.';
    end if;
    if old.check_out is null and new.check_out is not null then
      event_label := 'visit check-out';
      check_latitude := new.check_out_lat;
      check_longitude := new.check_out_lng;
    else
      return new;
    end if;
  end if;

  select d.latitude, d.longitude
    into customer_latitude, customer_longitude
  from public.distributors d
  where d.id = new.distributor_id and d.user_id = new.user_id;

  if not found then
    raise exception 'The selected customer does not belong to this employee.';
  end if;
  if customer_latitude is null or customer_longitude is null then
    raise exception 'Save the customer location before recording a visit.';
  end if;
  if check_latitude is null or check_longitude is null
    or check_latitude not between -90 and 90
    or check_longitude not between -180 and 180 then
    raise exception 'A valid GPS location is required for %.', event_label;
  end if;

  distance_meters := public.fieldtrack_distance_meters(
    check_latitude, check_longitude, customer_latitude, customer_longitude
  );
  if distance_meters > 50 then
    raise exception 'You are % metres from this customer. A visit can be recorded only within 50 metres.',
      round(distance_meters)::integer;
  end if;

  return new;
end;
$$;

drop trigger if exists customer_visit_geofence_insert_guard on public.customer_visits;
drop trigger if exists customer_visit_geofence_update_guard on public.customer_visits;
create trigger customer_visit_geofence_insert_guard
  before insert on public.customer_visits
  for each row execute function public.guard_fieldtrack_visit_geofence();
create trigger customer_visit_geofence_update_guard
  before update on public.customer_visits
  for each row execute function public.guard_fieldtrack_visit_geofence();

notify pgrst, 'reload schema';
