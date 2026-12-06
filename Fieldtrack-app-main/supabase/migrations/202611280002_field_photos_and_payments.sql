-- Field visit evidence and customer payment records.
alter table public.customer_visits
  add column if not exists site_photo_path text;
alter table public.expenses
  add column if not exists receipt_url text not null default '';

insert into storage.buckets (id, name, public)
values ('fieldtrack-attachments', 'fieldtrack-attachments', false)
on conflict (id) do update set public = false;

drop policy if exists "field attachments read own" on storage.objects;
drop policy if exists "field attachments insert own" on storage.objects;
drop policy if exists "field attachments delete own" on storage.objects;

create policy "field attachments read own"
  on storage.objects for select
  using (
    bucket_id = 'fieldtrack-attachments'
    and auth.uid()::text = (storage.foldername(name))[1]
  );
create policy "field attachments insert own"
  on storage.objects for insert
  with check (
    bucket_id = 'fieldtrack-attachments'
    and auth.uid()::text = (storage.foldername(name))[1]
  );
create policy "field attachments delete own"
  on storage.objects for delete
  using (
    bucket_id = 'fieldtrack-attachments'
    and auth.uid()::text = (storage.foldername(name))[1]
  );

create table if not exists public.customer_payments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  attendance_id uuid not null references public.attendance (id) on delete cascade,
  visit_id uuid not null references public.customer_visits (id) on delete restrict,
  distributor_id uuid not null references public.distributors (id) on delete restrict,
  payment_method text not null check (payment_method in ('cash', 'cheque')),
  amount numeric(12, 2) not null check (amount > 0),
  cheque_number text,
  bank_name text not null default '',
  payment_date date not null default current_date,
  notes text not null default '',
  created_at timestamptz not null default now(),
  constraint customer_payments_cheque_required check (
    payment_method <> 'cheque' or nullif(trim(cheque_number), '') is not null
  )
);

create index if not exists customer_payments_user_date_idx
  on public.customer_payments (user_id, payment_date desc);
create index if not exists customer_payments_visit_idx
  on public.customer_payments (visit_id, created_at desc);

alter table public.customer_payments enable row level security;
grant select, insert on public.customer_payments to authenticated;
drop policy if exists "customer payments select own" on public.customer_payments;
drop policy if exists "customer payments insert own" on public.customer_payments;
create policy "customer payments select own"
  on public.customer_payments for select
  using (auth.uid() = user_id);
create policy "customer payments insert own"
  on public.customer_payments for insert
  with check (
    auth.uid() = user_id
    and exists (
      select 1
      from public.customer_visits v
      where v.id = visit_id
        and v.user_id = auth.uid()
        and v.attendance_id = customer_payments.attendance_id
        and v.distributor_id = customer_payments.distributor_id
    )
  );

create or replace function public.guard_customer_payment_owner()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or new.user_id <> auth.uid() or not exists (
    select 1
    from public.customer_visits v
    where v.id = new.visit_id
      and v.user_id = new.user_id
      and v.attendance_id = new.attendance_id
      and v.distributor_id = new.distributor_id
  ) then
    raise exception 'Payment must belong to your customer visit.';
  end if;
  return new;
end;
$$;

drop trigger if exists customer_payment_owner_guard on public.customer_payments;
create trigger customer_payment_owner_guard
  before insert on public.customer_payments
  for each row execute function public.guard_customer_payment_owner();
