create table if not exists public.leads (
  id uuid primary key default gen_random_uuid(),
  company_name text not null check (btrim(company_name) <> ''),
  customer_name text not null default '',
  contact_name text not null default '',
  email text,
  phone text,
  status text not null default 'new'
    check (status in ('new', 'contacted', 'qualified', 'won', 'lost')),
  source text not null default '',
  notes text not null default '',
  assigned_to uuid references public.profiles (id) on delete set null,
  created_by uuid not null references auth.users (id) on delete restrict,
  next_follow_up_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Reconcile an existing leads table as well as a fresh install. CREATE TABLE IF
-- NOT EXISTS does not add columns when a legacy table already exists.
alter table public.leads
  add column if not exists company_name text,
  add column if not exists customer_name text not null default '',
  add column if not exists contact_name text not null default '',
  add column if not exists email text,
  add column if not exists phone text,
  add column if not exists status text not null default 'new',
  add column if not exists source text not null default '',
  add column if not exists notes text not null default '',
  add column if not exists assigned_to uuid
    references public.profiles (id) on delete set null,
  add column if not exists created_by uuid
    references auth.users (id) on delete restrict,
  add column if not exists next_follow_up_at timestamptz,
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

alter table public.leads
  alter column id set default gen_random_uuid();

alter table public.leads
  drop constraint if exists leads_assign_to_fkey;

create table if not exists public.lead_follow_ups (
  id uuid primary key default gen_random_uuid(),
  lead_id uuid not null references public.leads (id) on delete cascade,
  created_by uuid not null references auth.users (id) on delete restrict,
  activity_type text not null
    check (activity_type in ('call', 'email', 'meeting', 'note')),
  notes text not null check (btrim(notes) <> ''),
  next_follow_up_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists leads_assigned_updated_idx
  on public.leads (assigned_to, updated_at desc);
create index if not exists leads_created_by_updated_idx
  on public.leads (created_by, updated_at desc);
create index if not exists leads_follow_up_idx
  on public.leads (next_follow_up_at)
  where next_follow_up_at is not null;
create index if not exists lead_follow_ups_lead_created_idx
  on public.lead_follow_ups (lead_id, created_at desc);

alter table public.leads enable row level security;
alter table public.lead_follow_ups enable row level security;

drop policy if exists "leads read assigned or manager" on public.leads;
drop policy if exists "leads insert own or manager" on public.leads;
drop policy if exists "leads update assigned or manager" on public.leads;
drop policy if exists "leads delete manager" on public.leads;
create policy "leads read assigned or manager"
  on public.leads for select to authenticated
  using (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
    or assigned_to = auth.uid()
    or created_by = auth.uid()
  );
create policy "leads insert own or manager"
  on public.leads for insert to authenticated
  with check (
    created_by = auth.uid()
    and (
      assigned_to = auth.uid()
      or coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
        in ('manager', 'admin')
    )
  );
create policy "leads update assigned or manager"
  on public.leads for update to authenticated
  using (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
    or assigned_to = auth.uid()
    or created_by = auth.uid()
  )
  with check (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
    or assigned_to = auth.uid()
    or created_by = auth.uid()
  );
create policy "leads delete manager"
  on public.leads for delete to authenticated
  using (
    coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
      in ('manager', 'admin')
  );

drop policy if exists "lead follow-ups read assigned or manager"
  on public.lead_follow_ups;
drop policy if exists "lead follow-ups insert assigned or manager"
  on public.lead_follow_ups;
create policy "lead follow-ups read assigned or manager"
  on public.lead_follow_ups for select to authenticated
  using (
    exists (
      select 1
      from public.leads l
      where l.id = lead_id
        and (
          coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
            in ('manager', 'admin')
          or l.assigned_to = auth.uid()
          or l.created_by = auth.uid()
        )
    )
  );
create policy "lead follow-ups insert assigned or manager"
  on public.lead_follow_ups for insert to authenticated
  with check (
    created_by = auth.uid()
    and exists (
      select 1
      from public.leads l
      where l.id = lead_id
        and (
          coalesce(auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', '')
            in ('manager', 'admin')
          or l.assigned_to = auth.uid()
          or l.created_by = auth.uid()
        )
    )
  );

create or replace function public.guard_fieldtrack_lead_assignment()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  manager_access boolean := coalesce(
    auth.jwt() -> 'app_metadata' ->> 'fieldtrack_role', ''
  ) in ('manager', 'admin');
begin
  if new.company_name is null or btrim(new.company_name) = '' then
    raise exception 'A company or customer name is required.'
      using errcode = '23514';
  end if;
  if new.status is null
    or new.status not in ('new', 'contacted', 'qualified', 'won', 'lost') then
    raise exception 'Invalid lead status.'
      using errcode = '23514';
  end if;
  if tg_op = 'INSERT' then
    if new.created_by is distinct from auth.uid() then
      raise exception 'Leads must be created by the signed-in user.'
        using errcode = '42501';
    end if;
    if not manager_access and new.assigned_to is distinct from auth.uid() then
      raise exception 'Only a manager can assign a lead to another employee.'
        using errcode = '42501';
    end if;
  else
    if new.created_by is distinct from old.created_by then
      raise exception 'The lead creator cannot be changed.'
        using errcode = '42501';
    end if;
    if not manager_access and new.assigned_to is distinct from old.assigned_to then
      raise exception 'Only a manager can change lead assignment.'
        using errcode = '42501';
    end if;
  end if;

  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists leads_assignment_guard on public.leads;
create trigger leads_assignment_guard
  before insert or update on public.leads
  for each row execute function public.guard_fieldtrack_lead_assignment();

create or replace function public.create_lead_follow_up(
  p_lead_id uuid,
  p_activity_type text,
  p_notes text,
  p_next_follow_up_at timestamptz default null
)
returns public.lead_follow_ups
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
declare
  saved_follow_up public.lead_follow_ups;
begin
  insert into public.lead_follow_ups (
    lead_id,
    created_by,
    activity_type,
    notes,
    next_follow_up_at
  )
  values (
    p_lead_id,
    auth.uid(),
    p_activity_type,
    p_notes,
    p_next_follow_up_at
  )
  returning * into saved_follow_up;

  if p_next_follow_up_at is not null then
    update public.leads
      set next_follow_up_at = p_next_follow_up_at
      where id = p_lead_id;
    if not found then
      raise exception 'Lead follow-up could not update the lead.'
        using errcode = '42501';
    end if;
  end if;

  return saved_follow_up;
end;
$$;

grant select, insert, update, delete on public.leads to authenticated;
grant select, insert on public.lead_follow_ups to authenticated;
grant execute on function public.create_lead_follow_up(
  uuid, text, text, timestamptz
) to authenticated;
