create table public.farms (
  id uuid primary key default gen_random_uuid(),
  code text not null unique check (code = btrim(code) and code <> ''),
  name text not null check (btrim(name) <> '')
);

create table public.production_points (
  id uuid primary key default gen_random_uuid(),
  farm_id uuid not null references public.farms (id),
  code text not null check (code = btrim(code) and code <> ''),
  name text not null check (btrim(name) <> ''),
  is_main_office boolean not null default false,
  unique (farm_id, id),
  unique (farm_id, code)
);

create unique index production_points_one_main_office_per_farm
  on public.production_points (farm_id) where is_main_office;

alter table public.farms enable row level security;
alter table public.production_points enable row level security;

revoke all on public.farms, public.production_points from public, anon, authenticated;
