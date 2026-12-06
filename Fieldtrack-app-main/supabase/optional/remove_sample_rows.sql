-- OPTIONAL and MANUAL. Not a migration: it is never applied automatically.
-- Removes only rows that the old sample-data seed created. Run the SELECTs first.
-- Seeded rows are recognisable by the FT_SAMPLE_SEED_V1 marker.

-- 1) Preview
select 'tasks' as t, count(*) from public.tasks where notes like 'FT_SAMPLE_SEED_V1:%'
union all select 'distributors', count(*) from public.distributors where additional_info like 'FT_SAMPLE_SEED_V1:%'
union all select 'notifications', count(*) from public.notifications where body like 'FT_SAMPLE_SEED_V1:%'
union all select 'reports', count(*) from public.reports where summary like 'FT_SAMPLE_SEED_V1:%';

-- 2) Delete (uncomment after checking the preview). Visits linked to a sample
--    distributor are intentionally NOT deleted; the distributor delete will fail if any exist.
-- begin;
--   delete from public.tasks         where notes like 'FT_SAMPLE_SEED_V1:%';
--   delete from public.notifications where body like 'FT_SAMPLE_SEED_V1:%';
--   delete from public.reports       where summary like 'FT_SAMPLE_SEED_V1:%';
--   delete from public.distributors  where additional_info like 'FT_SAMPLE_SEED_V1:%';
-- commit;
