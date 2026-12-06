alter table public.distributors
  add column if not exists profile_image text not null default '',
  add column if not exists landline text not null default '',
  add column if not exists email text not null default '',
  add column if not exists additional_info text not null default '';

grant select, insert, update on public.distributors to authenticated;

notify pgrst, 'reload schema';
