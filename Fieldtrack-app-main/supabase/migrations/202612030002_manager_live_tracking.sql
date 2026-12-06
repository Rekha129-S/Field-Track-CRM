-- Managers can see only fresh locations for employees who are currently checked in
-- and have location sharing enabled. The role claim must be set server-side in
-- Supabase Auth app_metadata (fieldtrack_role = manager or admin).
create or replace function public.get_live_employee_locations(
  p_active_within_minutes integer default 2
)
returns table (
  user_id uuid,
  employee_name text,
  employee_code text,
  lat double precision,
  lng double precision,
  shared_at timestamptz
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
begin
  if coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      not in ('manager', 'admin') then
    raise exception 'Manager access is required'
      using errcode = '42501';
  end if;

  return query
    select distinct on (l.user_id)
      l.user_id,
      coalesce(nullif(p.full_name, ''), nullif(p.employee_code, ''), 'Employee'),
      coalesce(p.employee_code, ''),
      l.lat,
      l.lng,
      l.shared_at
    from public.locations l
    join public.profiles p on p.id = l.user_id
    join public.attendance a
      on a.user_id = l.user_id
      and a.work_date = (now() at time zone 'Asia/Kolkata')::date
      and a.check_in is not null
      and a.check_out is null
    where p.location_sharing is true
      and l.label = 'Live'
      and l.shared_at >= now() - make_interval(
        mins => greatest(1, least(coalesce(p_active_within_minutes, 2), 10))
      )
    order by l.user_id, l.shared_at desc;
end;
$$;

revoke all on function public.get_live_employee_locations(integer)
  from public, anon, authenticated;
grant execute on function public.get_live_employee_locations(integer) to authenticated;

notify pgrst, 'reload schema';
