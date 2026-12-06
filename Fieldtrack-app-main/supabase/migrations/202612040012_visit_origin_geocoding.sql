alter table public.customer_visits
  add column if not exists from_place_name text not null default '',
  add column if not exists from_place_address text not null default '',
  add column if not exists from_place_latitude double precision,
  add column if not exists from_place_longitude double precision,
  add column if not exists to_place_name text not null default '';

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'customer_visits_from_place_coordinates_valid'
      and conrelid = 'public.customer_visits'::regclass
  ) then
    alter table public.customer_visits
      add constraint customer_visits_from_place_coordinates_valid check (
        (
          from_place_latitude is null
          and from_place_longitude is null
        )
        or (
          from_place_latitude is not null
          and from_place_longitude is not null
          and from_place_latitude between -90 and 90
          and from_place_longitude between -180 and 180
        )
      );
  end if;
end;
$$;

create or replace function public.guard_fieldtrack_visit_place_names()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if btrim(coalesce(new.from_place_name, '')) = ''
    or btrim(coalesce(new.from_place_address, '')) = ''
    or new.from_place_latitude is null
    or new.from_place_longitude is null
    or btrim(coalesce(new.to_place_name, '')) = '' then
    raise exception 'Select a From place on the map or from search, and enter a To place name.';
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
