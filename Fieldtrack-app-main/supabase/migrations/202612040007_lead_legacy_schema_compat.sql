alter table public.leads
  add column if not exists customer_name text not null default '';

alter table public.leads
  alter column customer_name drop not null;

alter table public.leads
  alter column id set default gen_random_uuid();

alter table public.leads
  drop constraint if exists leads_assign_to_fkey;

create or replace function public.populate_fieldtrack_lead_customer_name()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if new.customer_name is null or btrim(new.customer_name) = '' then
    new.customer_name := nullif(btrim(new.company_name), '');
  end if;
  return new;
end;
$$;

drop trigger if exists leads_customer_name_compat on public.leads;
create trigger leads_customer_name_compat
  before insert or update of company_name, customer_name on public.leads
  for each row execute function public.populate_fieldtrack_lead_customer_name();

notify pgrst, 'reload schema';