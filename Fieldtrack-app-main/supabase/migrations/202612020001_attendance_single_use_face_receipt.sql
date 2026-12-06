-- Replay protection for face-verified check-in.
--
-- The guard trigger already requires a recent, successful, same-user face verification
-- event for every daily check-in. This makes that receipt SINGLE-USE: the same
-- face_verify_event_id can never back a second attendance row.
--
-- The daily "one attendance row per employee per day" rule already exists as
-- attendance_daily_employee_date (user_id, work_date) WHERE is_daily_record.
-- It is re-asserted here (idempotent) so a database that missed it is still protected.
--
-- Safe to run more than once. If historical duplicates exist the unique index cannot be
-- created; the script reports that with a NOTICE instead of failing the whole migration.

do $$
begin
  if not exists (
    select 1 from pg_indexes
    where schemaname = 'public' and indexname = 'attendance_daily_employee_date'
  ) then
    begin
      create unique index attendance_daily_employee_date
        on public.attendance (user_id, work_date)
        where is_daily_record = true;
    exception when unique_violation then
      raise notice 'attendance_daily_employee_date NOT created: duplicate daily rows exist. Resolve them, then re-run.';
    end;
  end if;

  if not exists (
    select 1 from pg_indexes
    where schemaname = 'public' and indexname = 'attendance_face_verify_event_single_use'
  ) then
    begin
      create unique index attendance_face_verify_event_single_use
        on public.attendance (face_verify_event_id)
        where face_verify_event_id is not null;
    exception when unique_violation then
      raise notice 'attendance_face_verify_event_single_use NOT created: a verification event is already reused by several rows. Resolve them, then re-run.';
    end;
  end if;
end $$;

notify pgrst, 'reload schema';
