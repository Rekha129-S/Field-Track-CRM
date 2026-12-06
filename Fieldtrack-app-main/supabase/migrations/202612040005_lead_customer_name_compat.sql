alter table public.leads
  add column if not exists customer_name text not null default '';
