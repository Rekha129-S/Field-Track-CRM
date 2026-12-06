create table if not exists public.employee_sample_data_seed_log (
  user_id uuid primary key references auth.users (id) on delete cascade,
  seeded_at timestamptz not null default now()
);

alter table public.employee_sample_data_seed_log enable row level security;

create or replace function public.seed_employee_demo_data()
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  employee_id uuid := auth.uid();
begin
  if employee_id is null then
    raise exception 'Sign in before adding sample data.';
  end if;

  insert into public.employee_sample_data_seed_log (user_id)
  values (employee_id)
  on conflict (user_id) do nothing;

  if not found then
    return jsonb_build_object(
      'seeded', false,
      'tasks', 0,
      'distributors', 0,
      'notifications', 0,
      'reports', 0
    );
  end if;

  insert into public.tasks (user_id, title, priority, status, due_date, notes)
  values
    (
      employee_id,
      '[SAMPLE] Call Metro Wholesale for weekly order',
      'high',
      'pending',
      (now() at time zone 'Asia/Kolkata')::date,
      'FT_SAMPLE_SEED_V1: Example record only; not a real assignment.'
    ),
    (
      employee_id,
      '[SAMPLE] Confirm stock with Sunshine Traders',
      'medium',
      'in_progress',
      (now() at time zone 'Asia/Kolkata')::date,
      'FT_SAMPLE_SEED_V1: Example record only; not a real assignment.'
    ),
    (
      employee_id,
      '[SAMPLE] Prepare route summary',
      'low',
      'pending',
      (now() at time zone 'Asia/Kolkata')::date + 1,
      'FT_SAMPLE_SEED_V1: Example record only; not a real assignment.'
    );

  insert into public.distributors (
    user_id,
    distributor_code,
    name,
    mobile,
    address,
    city,
    additional_info
  )
  values
    (
      employee_id,
      'DEMO-' || left(replace(employee_id::text, '-', ''), 8) || '-01',
      '[SAMPLE] Metro Wholesale',
      '0000000000',
      'Sample address - not a real customer',
      'Bengaluru',
      'FT_SAMPLE_SEED_V1: Example record only.'
    ),
    (
      employee_id,
      'DEMO-' || left(replace(employee_id::text, '-', ''), 8) || '-02',
      '[SAMPLE] Sunshine Traders',
      '0000000000',
      'Sample address - not a real customer',
      'Bengaluru',
      'FT_SAMPLE_SEED_V1: Example record only.'
    );

  insert into public.notifications (user_id, title, body, is_read)
  values
    (
      employee_id,
      '[SAMPLE] Route reminder',
      'FT_SAMPLE_SEED_V1: Example notification only.',
      false
    ),
    (
      employee_id,
      '[SAMPLE] Weekly report ready',
      'FT_SAMPLE_SEED_V1: Example notification only.',
      true
    );

  insert into public.reports (user_id, title, summary)
  values (
    employee_id,
    '[SAMPLE] Weekly field summary',
    'FT_SAMPLE_SEED_V1: Example report only. Replace with actual field results.'
  );

  return jsonb_build_object(
    'seeded', true,
    'tasks', 3,
    'distributors', 2,
    'notifications', 2,
    'reports', 1
  );
end;
$$;

create or replace function public.reset_my_today_attendance()
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  employee_id uuid := auth.uid();
  attendance_row public.attendance%rowtype;
  visit_count integer;
  expense_count integer;
begin
  if employee_id is null then
    raise exception 'Sign in before resetting attendance.';
  end if;

  select *
    into attendance_row
    from public.attendance
    where user_id = employee_id
      and work_date = (now() at time zone 'Asia/Kolkata')::date
      and is_daily_record = true
    for update;

  if not found then
    return jsonb_build_object(
      'deleted', false,
      'visits', 0,
      'expenses', 0
    );
  end if;

  if attendance_row.attendance_status <> 'present'
    or attendance_row.check_in is null
    or attendance_row.check_out is null then
    raise exception 'Only checked-out Present attendance can be reset.';
  end if;

  if exists (
    select 1
      from public.ad_hoc_orders
      where attendance_id = attendance_row.id
  ) or exists (
    select 1
      from public.customer_payments
      where attendance_id = attendance_row.id
  ) then
    raise exception
      'Reset blocked: customer orders or payments are linked to today. No records were deleted.';
  end if;

  select count(*)::integer
    into visit_count
    from public.customer_visits
    where attendance_id = attendance_row.id;

  select count(*)::integer
    into expense_count
    from public.expenses
    where attendance_id = attendance_row.id;

  delete from public.attendance
    where id = attendance_row.id;

  return jsonb_build_object(
    'deleted', true,
    'visits', visit_count,
    'expenses', expense_count
  );
end;
$$;

revoke all on function public.seed_employee_demo_data() from public, anon;
grant execute on function public.seed_employee_demo_data() to authenticated;
revoke all on function public.reset_my_today_attendance() from public, anon;
grant execute on function public.reset_my_today_attendance() to authenticated;

notify pgrst, 'reload schema';
