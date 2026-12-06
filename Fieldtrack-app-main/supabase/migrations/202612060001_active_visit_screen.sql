alter table public.customer_visits
  add column if not exists visit_type text not null default 'Demo',
  add column if not exists purpose text not null default 'Product Demo',
  add column if not exists lead_id uuid,
  add column if not exists document_paths text[] not null default '{}';

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'customer_visits_lead_id_fkey'
      and conrelid = 'public.customer_visits'::regclass
  ) then
    alter table public.customer_visits
      add constraint customer_visits_lead_id_fkey
      foreign key (lead_id) references public.leads(id) on delete set null;
  end if;
end;
$$;

grant update (
  site_photo_path,
  remarks,
  visit_type,
  purpose,
  lead_id,
  document_paths
) on public.customer_visits to authenticated;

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
      new.duration_minutes := greatest(
        1,
        round(extract(epoch from (new.check_out - old.check_in)) / 60)::integer
      );
    end if;
  end if;
  return new;
end;
$$;

notify pgrst, 'reload schema';
