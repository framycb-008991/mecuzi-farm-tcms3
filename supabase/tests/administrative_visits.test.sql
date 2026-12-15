begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(5);

insert into farm_private.memberships (issuer, user_id, state, role) values
  ('portal-test', '00000000-0000-0000-0000-000000000001', 'approved', 'reader'),
  ('portal-test', '00000000-0000-0000-0000-000000000002', 'approved', 'administrator');

select ok(not has_function_privilege('authenticated', 'public.tcms3_visits(text, uuid, boolean, text, jsonb, uuid)', 'EXECUTE'), 'No direct browser execution');
select is(tcms3_visits('portal-test', '00000000-0000-0000-0000-000000000001', false, 'visits.read', '{}', gen_random_uuid())->>'error', 'ACCESS_DENIED', 'Reader cannot list Farm visits');
select is(tcms3_visits('portal-test', '00000000-0000-0000-0000-000000000002', true, 'visits.read', '{}', gen_random_uuid())->>'error', 'GLOBAL_LOCKED', 'Global lock blocks Farm visits');
select is(tcms3_visits('portal-test', '00000000-0000-0000-0000-000000000002', false, 'visits.create', '{"visitorName":"Synthetic Visitor","visitedOn":"2026-12-15","requestId":"00000000-0000-0000-0000-000000000003"}', gen_random_uuid())->>'saved', 'true', 'Administrator can save a Farm visit');
select is(tcms3_visits('portal-test', '00000000-0000-0000-0000-000000000002', false, 'visits.read', '{}', gen_random_uuid())->0->>'visitorName', 'Synthetic Visitor', 'Administrator can read the saved Farm visit');
select * from finish();
rollback;
