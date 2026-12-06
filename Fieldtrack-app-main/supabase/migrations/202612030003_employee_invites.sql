-- Self-signup and manager-invited employees both provide name and employee ID
-- metadata. Copy it into the profile row created by the auth.users trigger.

do $$
begin
  if exists (
    select 1
    from public.profiles
    where nullif(btrim(employee_code), '') is not null
    group by lower(btrim(employee_code))
    having count(*) > 1
  ) then
    raise exception
      'Duplicate employee IDs exist; resolve them before applying this migration.';
  end if;
end;
$$;

create unique index if not exists profiles_employee_code_unique
  on public.profiles (lower(btrim(employee_code)))
  where nullif(btrim(employee_code), '') is not null;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  insert into public.profiles (id, full_name, email, employee_code)
  values (
    new.id,
    coalesce(
      nullif(btrim(new.raw_user_meta_data->>'full_name'), ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'Employee'
    ),
    coalesce(new.email, ''),
    coalesce(
      nullif(btrim(new.raw_user_meta_data->>'employee_code'), ''),
      'FT-' || upper(substr(replace(new.id::text, '-', ''), 1, 6))
    )
  );
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

revoke all on function public.handle_new_user() from public, anon, authenticated;
