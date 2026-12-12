begin;

alter table public.customer_visits
  add column if not exists completion_photo_paths text[] not null default '{}';

grant update (
  feedback,
  remarks,
  site_photo_path,
  completion_photo_paths
) on public.customer_visits to authenticated;

notify pgrst, 'reload schema';

commit;
