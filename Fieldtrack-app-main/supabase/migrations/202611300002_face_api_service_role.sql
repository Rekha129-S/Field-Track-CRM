-- The face API uses the Supabase service role for biometric templates and
-- audit-event writes. RLS stays enabled; the service role is server-only.
grant select, insert, update
  on public.employee_face_profiles to service_role;
grant select, insert
  on public.face_verification_events to service_role;

notify pgrst, 'reload schema';
