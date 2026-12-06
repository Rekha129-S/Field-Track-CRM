-- Keep one private enrollment photo for each active face profile.
alter table public.employee_face_profiles
  add column if not exists enrollment_photo_path text;

comment on column public.employee_face_profiles.enrollment_photo_path is
  'Private Storage path for the employee enrollment photo; deleted on consent revocation.';

insert into storage.buckets (
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
)
values (
  'employee-face-photos',
  'employee-face-photos',
  false,
  2097152,
  array['image/jpeg']
)
on conflict (id) do update
set public = false,
    file_size_limit = 2097152,
    allowed_mime_types = array['image/jpeg'];
