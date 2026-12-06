-- Grant the signed-in employee role only the operations used by the app.
-- Row-level security policies continue to restrict every row to its owner.
grant select on public.profiles to authenticated;
grant update (location_sharing) on public.profiles to authenticated;

grant select, insert on public.attendance to authenticated;
grant update (
  check_out,
  check_out_lat,
  check_out_lng,
  check_out_face_verified_at,
  check_out_face_match_distance,
  check_out_face_verify_event_id
) on public.attendance to authenticated;

grant select, insert on public.locations to authenticated;
grant select, update (status) on public.tasks to authenticated;
grant select, insert on public.reports to authenticated;
grant select, insert on public.leave_requests to authenticated;
grant select, update (is_read) on public.notifications to authenticated;
grant select, insert, update on public.distributors to authenticated;
grant select, insert on public.customer_visits to authenticated;
grant update (
  check_out,
  check_out_lat,
  check_out_lng,
  remarks,
  feedback
) on public.customer_visits to authenticated;
grant select, insert on public.expenses to authenticated;
grant select, insert on public.ad_hoc_orders to authenticated;
grant select, insert on public.customer_payments to authenticated;

notify pgrst, 'reload schema';
