drop trigger if exists customer_visit_geofence_insert_guard
  on public.customer_visits;
drop trigger if exists customer_visit_geofence_update_guard
  on public.customer_visits;
drop function if exists public.guard_fieldtrack_visit_geofence();

create or replace function public.guard_fieldtrack_visit_gps()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
declare
  check_latitude double precision;
  check_longitude double precision;
  event_label text;
begin
  if tg_op = 'INSERT' then
    check_latitude := new.check_in_lat;
    check_longitude := new.check_in_lng;
    event_label := 'visit check-in';
  elsif new.check_out is not null
    and new.check_out is distinct from old.check_out then
    check_latitude := new.check_out_lat;
    check_longitude := new.check_out_lng;
    event_label := 'visit check-out';
  else
    return new;
  end if;

  if check_latitude is null or check_longitude is null
    or check_latitude not between -90 and 90
    or check_longitude not between -180 and 180 then
    raise exception 'A valid GPS location is required for %.', event_label;
  end if;

  return new;
end;
$$;

drop trigger if exists customer_visit_gps_insert_guard
  on public.customer_visits;
drop trigger if exists customer_visit_gps_update_guard
  on public.customer_visits;
create trigger customer_visit_gps_insert_guard
  before insert on public.customer_visits
  for each row execute function public.guard_fieldtrack_visit_gps();
create trigger customer_visit_gps_update_guard
  before update of check_out, check_out_lat, check_out_lng
  on public.customer_visits
  for each row execute function public.guard_fieldtrack_visit_gps();

notify pgrst, 'reload schema';
