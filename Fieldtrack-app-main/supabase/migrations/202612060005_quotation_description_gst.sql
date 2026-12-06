alter table public.quotations
  add column if not exists description text not null default '',
  add column if not exists gst_percent double precision not null default 18
    constraint quotations_gst_percent_valid
    check (gst_percent between 0 and 100);

grant update (description, gst_percent)
  on public.quotations to authenticated;

notify pgrst, 'reload schema';
