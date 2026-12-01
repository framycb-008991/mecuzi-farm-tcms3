begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;
select plan(5);

select results_eq(
  $$select point.code, point.is_main_office
    from public.production_points as point
    join public.farms as farm on farm.id = point.farm_id
    where farm.code = 'MECUZI-DEMO' order by point.code$$,
  $$values ('A'::text, false), ('B'::text, true), ('C'::text, false)$$,
  'The demo farm has three production points with its office at Point B'
);
select ok(not has_table_privilege('anon', 'public.farms', 'SELECT'), 'Anonymous callers cannot list farms');
select ok(not has_table_privilege('authenticated', 'public.farms', 'SELECT'), 'An Auth session alone cannot list farms');
select ok(not has_table_privilege('anon', 'public.production_points', 'SELECT'), 'Anonymous callers cannot list production points');
select ok(not has_table_privilege('authenticated', 'public.production_points', 'SELECT'), 'An Auth session alone cannot list production points');

select * from finish();
rollback;
