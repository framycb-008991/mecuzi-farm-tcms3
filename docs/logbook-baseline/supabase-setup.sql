create extension if not exists "uuid-ossp";

create table if not exists public.events (
  id uuid primary key default uuid_generate_v4(),
  title varchar(255) not null,
  date timestamptz not null,
  location varchar(255) not null,
  category varchar(100) default 'General Visit',
  description text,
  created_at timestamptz default now()
);

create table if not exists public.attendees (
  id uuid primary key default uuid_generate_v4(),
  event_id uuid not null references public.events(id) on delete cascade,
  full_name varchar(255) not null,
  email varchar(255) not null,
  organization varchar(255),
  visitor_type varchar(100) default 'Partner',
  check_in_time timestamptz default now(),
  notes text
);

create index if not exists idx_attendees_event_id on public.attendees(event_id);
create index if not exists idx_events_date on public.events(date);

alter table public.events enable row level security;
alter table public.attendees enable row level security;

drop policy if exists "Public can view events" on public.events;
create policy "Public can view events" on public.events for select to anon, authenticated using (true);

drop policy if exists "Public can check in" on public.attendees;
create policy "Public can check in" on public.attendees for insert to anon, authenticated with check (true);

drop policy if exists "Staff can view attendees" on public.attendees;
create policy "Staff can view attendees" on public.attendees for select to authenticated using (true);

insert into public.events (title, date, location, category, description)
select * from (values
  ('Tzu Chi Foundation Mozambique - Donor & Partner Reception', '2026-10-15 09:00:00+02'::timestamptz, 'Maputo Headquarters', 'Donor Delegation', 'Executive briefing and partner alignment meeting.'),
  ('Nhamatanda Agriculture & Community Center Field Tour', '2026-10-20 08:30:00+02'::timestamptz, 'Nhamatanda District', 'Field Visit', 'Field demonstration of sustainable agriculture and community support programs.'),
  ('Sofala Educational & School Reconstruction Briefing', '2026-11-05 10:00:00+02'::timestamptz, 'Beira Center', 'Institutional Meeting', 'Presentation of completed educational infrastructure projects.')
) as sample(title, date, location, category, description)
where not exists (select 1 from public.events);
