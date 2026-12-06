-- The CRM stores assigned_to as a profile/auth user ID. Earlier cleanup
-- migrations dropped a differently named legacy constraint, leaving some
-- databases with an FK to employees instead.
alter table public.leads
  drop constraint if exists leads_assigned_to_fkey,
  drop constraint if exists leads_assign_to_fkey;

do $$
declare
  fk_name text;
begin
  for fk_name in
    select constraint_row.conname
    from pg_constraint as constraint_row
    join pg_class as referenced_table
      on referenced_table.oid = constraint_row.confrelid
    join pg_namespace as referenced_schema
      on referenced_schema.oid = referenced_table.relnamespace
    join pg_attribute as assigned_column
      on assigned_column.attrelid = constraint_row.conrelid
      and assigned_column.attname = 'assigned_to'
      and assigned_column.attnum = any(constraint_row.conkey)
    where constraint_row.conrelid = 'public.leads'::regclass
      and constraint_row.contype = 'f'
      and referenced_schema.nspname = 'public'
      and referenced_table.relname = 'employees'
  loop
    execute format(
      'alter table public.leads drop constraint %I',
      fk_name
    );
  end loop;
end $$;

notify pgrst, 'reload schema';
