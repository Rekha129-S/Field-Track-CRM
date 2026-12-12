alter table public.customer_visits
  drop constraint if exists customer_visits_feedback_valid;

alter table public.customer_visits
  add constraint customer_visits_feedback_valid
  check (
    feedback is null
    or feedback in (
      'good',
      'average',
      'poor',
      'successful',
      'follow-up',
      'not interested',
      'other'
    )
  );

notify pgrst, 'reload schema';
