-- The current CRM uses assigned_to -> profiles. Preserve legacy assign_to
-- values, but remove the obsolete FK that requires a matching employees row.
alter table public.leads
  drop constraint if exists leads_assign_to_fkey;
