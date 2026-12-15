begin transaction read only;
select to_regclass('public.farms'), to_regclass('public.production_points'),
 to_regclass('farm_private.memberships'), to_regclass('farm_private.access_audit'),
 to_regclass('farm_private.visits') as visits_expected_absent;
select proname,has_function_privilege('anon',oid,'execute') as anon_execute,
 has_function_privilege('authenticated',oid,'execute') as browser_execute,
 has_function_privilege('service_role',oid,'execute') as server_execute
 from pg_proc where pronamespace='public'::regnamespace and proname in ('tcms3_dispatch','tcms3_visits');
select count(*) as legacy_auth_accounts from auth.users;
select count(*) as production_points from public.production_points;
select state,role,owner_binding,count(*) from farm_private.memberships group by 1,2,3;
select id, public from storage.buckets;
select policyname,cmd from pg_policies where schemaname='storage';
rollback;
