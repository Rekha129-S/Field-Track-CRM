alter table public.expenses
  add column if not exists approval_status text not null default 'pending';

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'expenses_approval_status_valid'
      and conrelid = 'public.expenses'::regclass
  ) then
    alter table public.expenses
      add constraint expenses_approval_status_valid
      check (approval_status in ('pending', 'approved', 'rejected'));
  end if;
end $$;

create table if not exists public.quotations (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  customer_name text not null check (length(btrim(customer_name)) > 0),
  title text not null check (length(btrim(title)) > 0),
  line_items jsonb not null
    check (jsonb_typeof(line_items) = 'array' and jsonb_array_length(line_items) > 0),
  total numeric(12, 2) not null check (total >= 0),
  status text not null default 'draft'
    check (status in ('draft', 'sent', 'accepted', 'rejected')),
  created_at timestamptz not null default now()
);

create index if not exists quotations_user_created_idx
  on public.quotations (user_id, created_at desc);

alter table public.quotations enable row level security;

drop policy if exists "quotations select own" on public.quotations;
drop policy if exists "quotations insert own" on public.quotations;
create policy "quotations select own"
  on public.quotations for select
  using (auth.uid() = user_id);
create policy "quotations insert own"
  on public.quotations for insert
  with check (auth.uid() = user_id);

grant select on public.quotations to authenticated;
revoke insert on public.quotations from authenticated;
grant insert (user_id, customer_name, title, line_items, total)
  on public.quotations to authenticated;

-- Only privileged reviewers may change the approval state; employees can submit
-- expense records but cannot approve their own claims.
revoke insert on public.expenses from authenticated;
grant insert (
  user_id,
  attendance_id,
  expense_date,
  category,
  travel_mode,
  start_location,
  destination,
  kilometers,
  rate_per_km,
  amount,
  description,
  receipt_url
) on public.expenses to authenticated;

notify pgrst, 'reload schema';
