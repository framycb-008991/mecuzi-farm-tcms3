insert into public.farms (code, name)
values ('MECUZI-DEMO', 'Mecuzi Demo Farm');

insert into public.production_points (farm_id, code, name, is_main_office)
select farm.id, point.code, point.name, point.is_main_office
from public.farms as farm
cross join (values
  ('A', 'Point A', false),
  ('B', 'Point B', true),
  ('C', 'Point C', false)
) as point(code, name, is_main_office)
where farm.code = 'MECUZI-DEMO';
