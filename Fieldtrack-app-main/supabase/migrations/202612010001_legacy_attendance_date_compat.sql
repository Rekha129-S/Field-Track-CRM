-- Keep an older required attendance.date column in sync with work_date.
-- Newer FieldTrack code uses work_date; this preserves inserts from both
-- current and cached clients without weakening the legacy NOT NULL constraint.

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

notify pgrst, 'reload schema';
