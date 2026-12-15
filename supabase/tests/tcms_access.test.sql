begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(8);

select ok(not has_function_privilege('authenticated', 'public.tcms3_dispatch(text, uuid, boolean, text, jsonb, uuid)', 'EXECUTE'), 'Browser sessions cannot dispatch operations');
select is(tcms3_dispatch('portal-test', '00000000-0000-0000-0000-000000000001', false, 'access.status', '{}', gen_random_uuid())->>'state', 'none', 'New user has no access');
select is(tcms3_dispatch('portal-test', '00000000-0000-0000-0000-000000000001', false, 'access.request', '{}', gen_random_uuid())->>'state', 'pending', 'User can request access');
select is(tcms3_dispatch('portal-test', '00000000-0000-0000-0000-000000000001', false, 'access.request', '{}', gen_random_uuid())->>'version', '1', 'Duplicate request does not change version');

insert into farm_private.memberships (issuer, user_id, state, role)
values ('portal-test', '00000000-0000-0000-0000-000000000002', 'approved', 'administrator');

select is(tcms3_dispatch('portal-test', '00000000-0000-0000-0000-000000000002', false, 'access.decide', '{"userId":"00000000-0000-0000-0000-000000000001","version":1,"state":"approved","role":"reader","reason":"Test approval"}', gen_random_uuid())->>'state', 'approved', 'Admin can approve a scoped reader');
select is(tcms3_dispatch('portal-test', '00000000-0000-0000-0000-000000000001', true, 'points.read', '{}', gen_random_uuid())->>'error', 'GLOBAL_LOCKED', 'Global lock denies an approved reader');
select is(tcms3_dispatch('portal-test', '00000000-0000-0000-0000-000000000002', false, 'access.decide', '{"userId":"00000000-0000-0000-0000-000000000001","version":2,"state":"revoked","reason":"Test revocation"}', gen_random_uuid())->>'state', 'revoked', 'Admin can revoke reader access');
select is(tcms3_dispatch('portal-test', '00000000-0000-0000-0000-000000000001', false, 'points.read', '{}', gen_random_uuid())->>'error', 'ACCESS_DENIED', 'Revocation blocks the next protected read');
select * from finish();
rollback;
