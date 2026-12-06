alter table public.leads
  alter column id set default gen_random_uuid();
