begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(31);

insert into public.farms (id, code, name) values ('10000000-0000-0000-0000-000000000001', 'WF01', 'WF-01 test');
insert into public.production_points (id, farm_id, code, name) values
  ('20000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'A', 'Ponto A'),
  ('20000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', 'B', 'Ponto B');
insert into farm_private.fields (id, production_point_id, code, name, area_ha) values
  ('30000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000001', 'A-01', 'Talhão A', 5),
  ('30000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000002', 'B-01', 'Talhão B', 5);
insert into farm_private.memberships (issuer, user_id, state, role) values
  ('wf01-test', '40000000-0000-0000-0000-000000000001', 'approved', 'reader'),
  ('wf01-test', '40000000-0000-0000-0000-000000000002', 'approved', 'reader'),
  ('wf01-test', '40000000-0000-0000-0000-000000000003', 'approved', 'administrator');
insert into farm_private.field_assignments (field_id, issuer, user_id) values
  ('30000000-0000-0000-0000-000000000001', 'wf01-test', '40000000-0000-0000-0000-000000000001');
insert into farm_private.membership_grants (issuer, user_id, permission, production_point_id)
select 'wf01-test', '40000000-0000-0000-0000-000000000001', permission, point.id
from unnest(array['farm.fields.read', 'farm.field_reports.create', 'farm.field_reports.read']) as permission
cross join public.production_points point where point.farm_id = '10000000-0000-0000-0000-000000000001';
insert into farm_private.membership_grants (issuer, user_id, permission, field_id) values
  ('wf01-test', '40000000-0000-0000-0000-000000000002', 'farm.field_reports.review', '30000000-0000-0000-0000-000000000001');

create function pg_temp.dispatch(actor_suffix int, operation text, payload jsonb, locked boolean default false)
returns jsonb language sql as $$
  select public.tcms3_production('wf01-test', ('40000000-0000-0000-0000-00000000000' || actor_suffix)::uuid,
    locked, operation, payload, gen_random_uuid());
$$;

create temp table wf01_fixture (payload jsonb);
insert into wf01_fixture values (jsonb_build_object(
  'clientCommandId', gen_random_uuid(), 'fieldId', '30000000-0000-0000-0000-000000000001',
  'schemaVersion', 1, 'type', 'harvest', 'capturedAt', now(), 'attachmentIds', '[]'::jsonb,
  'authorId', '40000000-0000-0000-0000-000000000002',
  'data', jsonb_build_object('activityDate', (now() at time zone 'Africa/Maputo')::date, 'qtyKg', 25, 'moisturePct', 0)
));

select is(jsonb_array_length(pg_temp.dispatch(1, 'fields.read', '{}')), 1, 'only the assigned plot is visible');
select is((pg_temp.dispatch(1, 'fields.read', '{}')->0)->>'code', 'A-01', 'assigned plot is A-01');
select is(pg_temp.dispatch(1, 'field_reports.create', payload || '{"fieldId":"30000000-0000-0000-0000-000000000002"}')->>'error',
  'ACCESS_DENIED', 'point grant alone cannot authorize an unassigned plot') from wf01_fixture;
select is(pg_temp.dispatch(2, 'field_reports.create', payload)->>'error', 'ACCESS_DENIED', 'reviewer cannot submit') from wf01_fixture;
select is(pg_temp.dispatch(1, 'field_reports.create', jsonb_set(payload, '{data,qtyKg}', '-1'))->>'error',
  'VALIDATION_ERROR', 'negative quantity is rejected') from wf01_fixture;
select is(pg_temp.dispatch(1, 'field_reports.create', payload)->>'reviewStatus', 'pending_review', 'submission goes to review') from wf01_fixture;
select is((select author_id::text from farm_private.field_reports where author_issuer = 'wf01-test'),
  '40000000-0000-0000-0000-000000000001', 'author is derived from trusted actor');
select is(pg_temp.dispatch(1, 'field_reports.create', payload)->>'duplicate', 'true', 'identical replay is accepted once') from wf01_fixture;
select is(pg_temp.dispatch(1, 'field_reports.create', jsonb_set(payload, '{data,qtyKg}', '30'))->>'error',
  'CONFLICT', 'changed replay is rejected') from wf01_fixture;
select is((select count(*) from farm_private.field_reports where author_issuer = 'wf01-test'), 1::bigint, 'one stored report after replay');
select is(jsonb_array_length(pg_temp.dispatch(1, 'field_reports.list_own', '{}')), 1, 'author sees own report');
select is(jsonb_array_length(pg_temp.dispatch(2, 'field_reports.list_own', '{}')), 0, 'another user sees no own reports');
select is(jsonb_array_length(pg_temp.dispatch(2, 'field_reports.review_queue', '{}')), 1, 'reviewer sees pending scoped report');
select is(pg_temp.dispatch(3, 'field_reports.review_queue', '{}')->>'error', 'ACCESS_DENIED', 'administrator needs an explicit review grant');

create temp view wf01_review as
select jsonb_build_object('id', id, 'expectedVersion', 1) as payload
from farm_private.field_reports where author_issuer = 'wf01-test';
select is(pg_temp.dispatch(1, 'field_reports.review', payload || '{"decision":"approved"}')->>'error',
  'ACCESS_DENIED', 'author cannot review their own report') from wf01_review;
select is(pg_temp.dispatch(2, 'field_reports.review', payload || '{"decision":"flagged"}')->>'error',
  'VALIDATION_ERROR', 'flag requires a reason') from wf01_review;
select is(pg_temp.dispatch(2, 'field_reports.review', payload || '{"decision":"flagged","reason":"Confirmar quantidade"}')->>'version',
  '2', 'flag records review version') from wf01_review;
select is((pg_temp.dispatch(1, 'field_reports.list_own', '{}')->0)->>'reason', 'Confirmar quantidade', 'author sees flag reason');
select is(pg_temp.dispatch(2, 'field_reports.review', payload || '{"decision":"approved"}')->>'error',
  'CONFLICT', 'second review is rejected') from wf01_review;
select is((select count(*) from farm_private.field_report_audit where actor_issuer = 'wf01-test'), 2::bigint, 'submission and review are audited once');

create temp table wf01_more (kind text primary key, payload jsonb);
insert into wf01_more
select kind, payload || jsonb_build_object('clientCommandId', gen_random_uuid(), 'type', kind,
  'data', jsonb_build_object('activityDate', payload->'data'->'activityDate') || fields)
from wf01_fixture cross join (values
  ('inspection', '{"healthStatus":"good","pestObserved":"none","areaInspectedHa":3}'::jsonb),
  ('planting', '{"cropPlanted":"caju_dwarf","areaM2":1500}'::jsonb),
  ('issue', jsonb_build_object('issueType', 'pest', 'severity', 'critical_urgent', 'detectedAt', now() - interval '61 minutes'))
) types(kind, fields);

select is(pg_temp.dispatch(1, 'field_reports.create', payload)->>'reviewStatus', 'pending_review', 'inspection can be submitted')
  from wf01_more where kind = 'inspection';
select is(pg_temp.dispatch(1, 'field_reports.create', jsonb_set(payload, '{data,areaM2}', '50001'))->>'error',
  'VALIDATION_ERROR', 'planted area cannot exceed plot size') from wf01_more where kind = 'planting';
select is(pg_temp.dispatch(1, 'field_reports.create', payload)->>'reviewStatus', 'pending_review', 'planting can be submitted')
  from wf01_more where kind = 'planting';
select is(pg_temp.dispatch(1, 'field_reports.create', payload)->>'reviewStatus', 'pending_review', 'issue can be submitted')
  from wf01_more where kind = 'issue';
select ok((select late_report from farm_private.field_reports where author_issuer = 'wf01-test' and report_type = 'issue'),
  'issue reported after 60 minutes is marked late');
select is(pg_temp.dispatch(2, 'field_reports.review', jsonb_build_object('id', id, 'expectedVersion', 1, 'decision', 'approved'))->>'reviewStatus',
  'approved', 'reviewer can approve an in-scope submission')
  from farm_private.field_reports where author_issuer = 'wf01-test' and report_type = 'inspection';
update farm_private.membership_grants set revoked_at = now() where issuer = 'wf01-test' and permission = 'farm.field_reports.review';
select is(pg_temp.dispatch(2, 'field_reports.review_queue', '{}')->>'error', 'ACCESS_DENIED', 'revoked review grant takes effect');

select is(pg_temp.dispatch(1, 'fields.read', '{}', true)->>'error', 'GLOBAL_LOCKED', 'Portal global lock is enforced');
update farm_private.memberships set state = 'revoked', role = null where issuer = 'wf01-test' and user_id = '40000000-0000-0000-0000-000000000001';
select is(pg_temp.dispatch(1, 'field_reports.list_own', '{}')->>'error', 'ACCESS_DENIED', 'revoked membership is denied');
select ok(not has_function_privilege('anon', 'public.tcms3_production(text,uuid,boolean,text,jsonb,uuid)', 'EXECUTE')
  and not has_function_privilege('authenticated', 'public.tcms3_production(text,uuid,boolean,text,jsonb,uuid)', 'EXECUTE')
  and has_function_privilege('service_role', 'public.tcms3_production(text,uuid,boolean,text,jsonb,uuid)', 'EXECUTE'), 'dispatch is service-role only');
select ok(not has_table_privilege('authenticated', 'farm_private.field_reports', 'SELECT,INSERT')
  and not has_table_privilege('anon', 'farm_private.field_report_reviews', 'SELECT,INSERT'), 'client roles have no direct report or review access');

select * from finish();
rollback;
