-- Require server-recorded face verification events for daily attendance.
-- Existing historical attendance rows are preserved; legacy non-daily rows are unaffected.

alter table public.attendance
  add column if not exists check_out_face_verified_at timestamptz,
  add column if not exists check_out_face_match_distance double precision,
  add column if not exists check_out_face_verify_event_id uuid;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'attendance_check_out_face_verify_event_id_fkey'
      and conrelid = 'public.attendance'::regclass
  ) then
    alter table public.attendance
      add constraint attendance_check_out_face_verify_event_id_fkey
      foreign key (check_out_face_verify_event_id)
      references public.face_verification_events (id)
      on delete set null;
  end if;
end $$;

-- Biometric templates and verification events are managed only by the trusted face API.
drop policy if exists "face profiles select own" on public.employee_face_profiles;
drop policy if exists "face profiles insert own" on public.employee_face_profiles;
drop policy if exists "face profiles update own" on public.employee_face_profiles;
drop policy if exists "face profiles delete own" on public.employee_face_profiles;
drop policy if exists "face events insert own" on public.face_verification_events;
revoke all on public.employee_face_profiles from anon, authenticated;
revoke insert, update, delete on public.face_verification_events from anon, authenticated;

create or replace function public.guard_fieldtrack_daily_attendance()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  verification_event public.face_verification_events%rowtype;
begin
  if tg_op = 'INSERT' and new.is_daily_record then
    if new.user_id <> auth.uid() then
      raise exception 'Attendance can only be recorded for the signed-in employee.';
    end if;

    if new.attendance_status = 'present' then
      if new.check_in is null then
        raise exception 'Present attendance requires a check-in time.';
      end if;
      if coalesce(new.check_in_photo, '') <> '' then
        raise exception 'Selfie attendance is disabled. Face verification is required.';
      end if;
      if new.check_in_lat is null or new.check_in_lng is null
        or new.check_in_lat not between -90 and 90
        or new.check_in_lng not between -180 and 180 then
        raise exception 'A valid GPS location is required for check-in.';
      end if;
      if new.work_date <> (now() at time zone 'Asia/Kolkata')::date
        or new.check_in < now() - interval '2 minutes'
        or new.check_in > now() + interval '30 seconds' then
        raise exception 'Check-in date or time is invalid.';
      end if;
      if new.face_verified_at is null or new.face_verify_event_id is null
        or new.face_match_distance is null then
        raise exception 'A successful face verification is required for check-in.';
      end if;

      select * into verification_event
      from public.face_verification_events
      where id = new.face_verify_event_id;

      if not found
        or verification_event.user_id <> new.user_id
        or verification_event.purpose <> 'check_in'
        or not verification_event.success
        or verification_event.created_at < now() - interval '2 minutes'
        or verification_event.created_at > now() + interval '30 seconds'
        or abs(extract(epoch from (verification_event.created_at - new.check_in))) > 120
        or abs(extract(epoch from (verification_event.created_at - new.face_verified_at))) > 120
        or verification_event.distance is distinct from new.face_match_distance::real then
        raise exception 'A recent successful face verification is required for check-in.';
      end if;
    elsif new.attendance_status in ('leave', 'weekly_off')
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
      or new.check_in_photo is distinct from old.check_in_photo
      or new.face_verified_at is distinct from old.face_verified_at
      or new.face_match_distance is distinct from old.face_match_distance
      or new.face_verify_event_id is distinct from old.face_verify_event_id then
      raise exception 'Daily attendance check-in details cannot be changed after they are recorded.';
    end if;
    if old.check_out is not null then
      raise exception 'Attendance is already checked out.';
    end if;
    if new.check_out is not null then
      if old.attendance_status <> 'present' then
        raise exception 'Only Present attendance can be checked out.';
      end if;
      if new.check_out_lat is null or new.check_out_lng is null
        or new.check_out_lat not between -90 and 90
        or new.check_out_lng not between -180 and 180 then
        raise exception 'A valid GPS location is required for check-out.';
      end if;
      if new.work_date <> (now() at time zone 'Asia/Kolkata')::date
        or new.check_out < now() - interval '2 minutes'
        or new.check_out > now() + interval '30 seconds' then
        raise exception 'Check-out time is invalid.';
      end if;
      if new.check_out_face_verified_at is null
        or new.check_out_face_match_distance is null
        or new.check_out_face_verify_event_id is null then
        raise exception 'A successful face verification is required for check-out.';
      end if;

      select * into verification_event
      from public.face_verification_events
      where id = new.check_out_face_verify_event_id;

      if not found
        or verification_event.user_id <> new.user_id
        or verification_event.purpose <> 'check_out'
        or not verification_event.success
        or verification_event.created_at < now() - interval '2 minutes'
        or verification_event.created_at > now() + interval '30 seconds'
        or abs(extract(epoch from (verification_event.created_at - new.check_out))) > 120
        or abs(extract(epoch from (verification_event.created_at - new.check_out_face_verified_at))) > 120
        or verification_event.distance is distinct from new.check_out_face_match_distance::real then
        raise exception 'A recent successful face verification is required for check-out.';
      end if;

      if exists (
        select 1 from public.customer_visits
        where attendance_id = old.id and check_out is null
      ) then
        raise exception 'Check out from the active customer visit before ending attendance.';
      end if;
    elsif new.check_out_face_verified_at is not null
      or new.check_out_face_match_distance is not null
      or new.check_out_face_verify_event_id is not null then
      raise exception 'Check-out verification data requires a check-out.';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists fieldtrack_daily_attendance_guard on public.attendance;
create trigger fieldtrack_daily_attendance_guard
  before insert or update on public.attendance
  for each row execute function public.guard_fieldtrack_daily_attendance();
