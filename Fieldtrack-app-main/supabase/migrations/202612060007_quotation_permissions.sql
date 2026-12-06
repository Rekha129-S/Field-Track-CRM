alter table public.quotations
  add column if not exists description text not null default '',
  add column if not exists gst_percent double precision not null default 18
    constraint quotations_gst_percent_valid
    check (gst_percent between 0 and 100);

alter table public.quotations enable row level security;

drop policy if exists "quotations select own" on public.quotations;
create policy "quotations select own"
  on public.quotations for select
  using (auth.uid() = user_id);

drop policy if exists "quotations insert own" on public.quotations;
create policy "quotations insert own"
  on public.quotations for insert
  with check (auth.uid() = user_id);

drop policy if exists "quotations update own" on public.quotations;
create policy "quotations update own"
  on public.quotations for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

revoke all on public.quotations from anon;
grant select, insert, update on public.quotations to authenticated;

notify pgrst, 'reload schema';
