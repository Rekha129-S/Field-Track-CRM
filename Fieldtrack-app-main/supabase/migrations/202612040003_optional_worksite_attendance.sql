-- Attendance always requires valid captured GPS, but a worksite is optional.
-- If an active worksite is assigned, enforce its 50 m geofence on check-in/out.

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

notify pgrst, 'reload schema';
