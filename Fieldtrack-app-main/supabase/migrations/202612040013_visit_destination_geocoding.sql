alter table public.customer_visits
  add column if not exists to_place_address text not null default '',
  add column if not exists to_place_latitude double precision,
  add column if not exists to_place_longitude double precision;

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'customer_visits_to_place_coordinates_valid'
      and conrelid = 'public.customer_visits'::regclass
  ) then
    alter table public.customer_visits
      add constraint customer_visits_to_place_coordinates_valid check (
        (
          to_place_latitude is null
          and to_place_longitude is null
        )
        or (
          to_place_latitude is not null
          and to_place_longitude is not null
          and to_place_latitude between -90 and 90
          and to_place_longitude between -180 and 180
        )
      );
  end if;
end;
$$;

notify pgrst, 'reload schema';
