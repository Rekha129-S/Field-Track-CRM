-- Remove dummy-data and attendance-wiping RPCs that the employee app no longer uses.
--
--  * seed_employee_demo_data()    inserted "[SAMPLE]" tasks, distributors, notifications
--                                 and reports. Real employees must never get fake data.
--  * reset_my_today_attendance()  let an employee DELETE their own checked-out attendance
--                                 row (and cascade to its visits/expenses) and then check
--                                 in again with a fresh face verification. That defeats the
--                                 "one verified attendance per day" guarantee.
--
-- This migration only drops the two functions. It does NOT delete any table or any existing
-- row, so historical attendance and all existing records are untouched. To remove the
-- already-inserted [SAMPLE] rows, review and run supabase/optional/remove_sample_rows.sql
-- yourself.

drop function if exists public.seed_employee_demo_data();
drop function if exists public.reset_my_today_attendance();

notify pgrst, 'reload schema';
