alter table public.customer_visits
  add column if not exists from_place_name text not null default '',
  add column if not exists to_place_name text not null default '';

create or replace function public.guard_fieldtrack_visit_place_names()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if btrim(coalesce(new.from_place_name, '')) = ''
    or btrim(coalesce(new.to_place_name, '')) = '' then
    raise exception 'Enter both the From and To place names for this visit.';
  end if;
  return new;
end;
$$;

drop trigger if exists customer_visits_place_names_insert_guard
  on public.customer_visits;
create trigger customer_visits_place_names_insert_guard
  before insert on public.customer_visits
  for each row execute function public.guard_fieldtrack_visit_place_names();

notify pgrst, 'reload schema';
