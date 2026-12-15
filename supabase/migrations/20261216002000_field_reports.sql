create table farm_private.fields (
  id uuid primary key default gen_random_uuid(),
  production_point_id uuid not null references public.production_points (id),
  code text not null check (btrim(code) <> ''),
  name text not null check (btrim(name) <> ''),
  area_ha numeric(12, 4) not null check (area_ha > 0),
  crop text,
  water_source text,
  unique (production_point_id, code)
);

create table farm_private.field_assignments (
  field_id uuid not null references farm_private.fields (id),
  issuer text not null,
  user_id uuid not null,
  valid_from timestamptz not null default now(),
  valid_to timestamptz check (valid_to > valid_from),
  primary key (field_id, issuer, user_id, valid_from),
  foreign key (issuer, user_id) references farm_private.memberships (issuer, user_id)
);

-- Provision assignments and grants through reviewed database maintenance.
create table farm_private.membership_grants (
  id uuid primary key default gen_random_uuid(),
  issuer text not null,
  user_id uuid not null,
  permission text not null check (permission in (
    'farm.fields.read', 'farm.field_reports.create', 'farm.field_reports.read', 'farm.field_reports.review'
  )),
  field_id uuid references farm_private.fields (id),
  production_point_id uuid references public.production_points (id),
  revoked_at timestamptz,
  foreign key (issuer, user_id) references farm_private.memberships (issuer, user_id),
  check (num_nonnulls(field_id, production_point_id) = 1)
);

create unique index membership_grants_active_scope
  on farm_private.membership_grants (issuer, user_id, permission, field_id, production_point_id)
  nulls not distinct where revoked_at is null;

create table farm_private.field_reports (
  id uuid primary key default gen_random_uuid(),
  field_id uuid not null references farm_private.fields (id),
  author_issuer text not null,
  author_id uuid not null,
  client_command_id uuid not null,
  command_payload jsonb not null,
  captured_at timestamptz not null,
  received_at timestamptz not null default statement_timestamp(),
  schema_version integer not null check (schema_version = 1),
  report_type text not null check (report_type in ('harvest', 'inspection', 'planting', 'issue')),
  data jsonb not null check (jsonb_typeof(data) = 'object'),
  late_report boolean not null default false,
  foreign key (author_issuer, author_id) references farm_private.memberships (issuer, user_id),
  unique (author_issuer, author_id, client_command_id)
);

create index field_reports_field_received on farm_private.field_reports (field_id, received_at desc, id);
create index field_reports_author_received on farm_private.field_reports (author_issuer, author_id, received_at desc, id);

create table farm_private.field_report_reviews (
  report_id uuid primary key references farm_private.field_reports (id),
  reviewer_issuer text not null,
  reviewer_id uuid not null,
  decision text not null check (decision in ('approved', 'flagged')),
  reason text,
  reviewed_at timestamptz not null default statement_timestamp(),
  correlation_id uuid not null,
  foreign key (reviewer_issuer, reviewer_id) references farm_private.memberships (issuer, user_id),
  check (decision <> 'flagged' or (reason is not null and length(btrim(reason)) between 1 and 500))
);

create table farm_private.field_report_audit (
  id bigint generated always as identity primary key,
  report_id uuid not null references farm_private.field_reports (id),
  actor_issuer text not null,
  actor_id uuid not null,
  operation text not null,
  correlation_id uuid not null,
  occurred_at timestamptz not null default statement_timestamp()
);

alter table farm_private.fields enable row level security;
alter table farm_private.field_assignments enable row level security;
alter table farm_private.membership_grants enable row level security;
alter table farm_private.field_reports enable row level security;
alter table farm_private.field_report_reviews enable row level security;
alter table farm_private.field_report_audit enable row level security;
revoke all on farm_private.fields, farm_private.field_assignments, farm_private.membership_grants,
  farm_private.field_reports, farm_private.field_report_reviews, farm_private.field_report_audit
  from public, anon, authenticated;

create function farm_private.has_field_grant(p_issuer text, p_actor uuid, p_permission text, p_field uuid, p_point uuid)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select from farm_private.membership_grants
    where issuer = p_issuer and user_id = p_actor and permission = p_permission and revoked_at is null
      and (field_id = p_field or production_point_id = p_point)
  );
$$;

create function farm_private.has_field_assignment(p_issuer text, p_actor uuid, p_field uuid)
returns boolean language sql stable set search_path = '' as $$
  select exists (
    select from farm_private.field_assignments
    where issuer = p_issuer and user_id = p_actor and field_id = p_field
      and valid_from <= statement_timestamp() and (valid_to is null or valid_to > statement_timestamp())
  );
$$;

revoke all on function farm_private.has_field_grant(text, uuid, text, uuid, uuid),
  farm_private.has_field_assignment(text, uuid, uuid) from public, anon, authenticated;

create function public.tcms3_production(
  p_issuer text, p_actor uuid, p_global_locked boolean, p_operation text,
  p_payload jsonb, p_correlation uuid
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  member farm_private.memberships%rowtype;
  plot farm_private.fields%rowtype;
  report farm_private.field_reports%rowtype;
  validation constant jsonb := '{"error":"VALIDATION_ERROR"}';
  denied constant jsonb := '{"error":"ACCESS_DENIED"}';
  conflict constant jsonb := '{"error":"CONFLICT"}';
  report_data jsonb;
  kind text;
  command_id uuid;
  capture_time timestamptz;
  detected_time timestamptz;
  activity_date date;
  local_today date := (statement_timestamp() at time zone 'Africa/Maputo')::date;
  review_decision text;
  review_reason text;
  page_number integer;
  point_filter uuid;
  field_filter uuid;
  type_filter text;
  status_filter text;
  since_time timestamptz;
begin
  select * into member from farm_private.memberships where issuer = p_issuer and user_id = p_actor for share;
  if p_global_locked is distinct from false and member.owner_binding is distinct from true then
    return '{"error":"GLOBAL_LOCKED"}';
  end if;
  if member.state is distinct from 'approved' then return denied; end if;
  if jsonb_typeof(p_payload) is distinct from 'object' or p_correlation is null then return validation; end if;

  if p_operation = 'fields.read' then
    return coalesce((select jsonb_agg(jsonb_build_object(
      'id', f.id, 'code', f.code, 'name', f.name, 'areaHa', f.area_ha, 'crop', f.crop,
      'waterSource', f.water_source, 'productionPointId', f.production_point_id
    ) order by f.code, f.id) from farm_private.fields f
      where farm_private.has_field_assignment(p_issuer, p_actor, f.id)
        and farm_private.has_field_grant(p_issuer, p_actor, 'farm.fields.read', f.id, f.production_point_id)
    ), '[]'::jsonb);
  end if;

  if p_operation = 'field_reports.create' then
    select * into plot from farm_private.fields where id = (p_payload->>'fieldId')::uuid for share;
    if not found or not farm_private.has_field_assignment(p_issuer, p_actor, plot.id)
      or not farm_private.has_field_grant(p_issuer, p_actor, 'farm.field_reports.create', plot.id, plot.production_point_id)
    then return denied; end if;

    command_id := (p_payload->>'clientCommandId')::uuid;
    if command_id is null then return validation; end if;
    perform pg_advisory_xact_lock(hashtextextended(jsonb_build_array(p_issuer, p_actor, command_id)::text, 0));
    select * into report from farm_private.field_reports
      where author_issuer = p_issuer and author_id = p_actor and client_command_id = command_id;
    if found then
      if report.command_payload <> p_payload then return conflict; end if;
      return jsonb_build_object('id', report.id, 'shortId', left(report.id::text, 8),
        'reviewStatus', 'pending_review', 'version', 1, 'duplicate', true);
    end if;

    kind := p_payload->>'type';
    report_data := p_payload->'data';
    capture_time := (p_payload->>'capturedAt')::timestamptz;
    activity_date := (report_data->>'activityDate')::date;
    if kind is null or kind not in ('harvest', 'inspection', 'planting', 'issue')
      or (p_payload->'schemaVersion') is distinct from '1'::jsonb
      or jsonb_typeof(report_data) is distinct from 'object'
      or capture_time is null or not isfinite(capture_time) or capture_time > statement_timestamp() + interval '5 minutes'
      or activity_date is null or activity_date not between local_today - 7 and local_today
      or (report_data ? 'notes' and (jsonb_typeof(report_data->'notes') <> 'string' or length(report_data->>'notes') > 2000))
      or p_payload->>'cropCycleId' is not null
      or p_payload->'attachmentIds' is distinct from '[]'::jsonb
    then return validation; end if;

    case kind
      when 'harvest' then
        if jsonb_typeof(report_data->'qtyKg') is distinct from 'number'
          or (report_data->>'qtyKg')::numeric not between 0.5 and 100000
          or mod((report_data->>'qtyKg')::numeric, 0.5) <> 0
          or (report_data ? 'qualityGrade' and coalesce(report_data->>'qualityGrade', '') not in ('grade_a', 'grade_b', 'grade_c'))
          or (report_data ? 'nutsPerKg' and (jsonb_typeof(report_data->'nutsPerKg') <> 'number'
            or (report_data->>'nutsPerKg')::numeric not between 50 and 400 or mod((report_data->>'nutsPerKg')::numeric, 1) <> 0))
          or (report_data ? 'moisturePct' and (jsonb_typeof(report_data->'moisturePct') <> 'number'
            or (report_data->>'moisturePct')::numeric not between 0 and 100 or mod((report_data->>'moisturePct')::numeric, 0.1) <> 0))
        then return validation; end if;
      when 'inspection' then
        if coalesce(report_data->>'healthStatus', '') not in ('optimal', 'good', 'attention', 'critical')
          or jsonb_typeof(report_data->'pestObserved') is distinct from 'string'
          or length(btrim(report_data->>'pestObserved')) not between 1 and 120
          or (report_data ? 'areaInspectedHa' and (jsonb_typeof(report_data->'areaInspectedHa') <> 'number'
            or (report_data->>'areaInspectedHa')::numeric <= 0 or (report_data->>'areaInspectedHa')::numeric > plot.area_ha))
        then return validation; end if;
      when 'planting' then
        if coalesce(report_data->>'cropPlanted', '') not in (
          'caju_dwarf', 'caju_cowpea', 'caju_clone', 'vegetables', 'caju_mixed', 'green_manure', 'cowpea_maize', 'cowpea_b')
          or jsonb_typeof(report_data->'areaM2') is distinct from 'number'
          or (report_data->>'areaM2')::numeric <= 0 or (report_data->>'areaM2')::numeric > plot.area_ha * 10000
          or (report_data ? 'seedsUsedKg' and (jsonb_typeof(report_data->'seedsUsedKg') <> 'number'
            or (report_data->>'seedsUsedKg')::numeric < 0))
        then return validation; end if;
      when 'issue' then
        detected_time := (report_data->>'detectedAt')::timestamptz;
        if detected_time is null or not isfinite(detected_time) or detected_time > statement_timestamp()
          or coalesce(report_data->>'severity', '') not in ('low', 'medium', 'critical_urgent')
          or coalesce(report_data->>'issueType', '') not in ('pest', 'fungal_disease', 'irrigation_fault', 'wildfire_damage', 'water', 'other')
        then return validation; end if;
    end case;

    insert into farm_private.field_reports (
      field_id, author_issuer, author_id, client_command_id, command_payload, captured_at, schema_version, report_type, data, late_report
    ) values (
      plot.id, p_issuer, p_actor, command_id, p_payload, capture_time, 1, kind, report_data,
      coalesce(detected_time < statement_timestamp() - interval '60 minutes', false)
    ) returning * into report;
    insert into farm_private.field_report_audit (report_id, actor_issuer, actor_id, operation, correlation_id)
      values (report.id, p_issuer, p_actor, p_operation, p_correlation);
    return jsonb_build_object('id', report.id, 'shortId', left(report.id::text, 8),
      'reviewStatus', 'pending_review', 'version', 1, 'duplicate', false);
  end if;

  if p_operation = 'field_reports.review' then
    select * into report from farm_private.field_reports where id = (p_payload->>'id')::uuid for update;
    if not found or (report.author_issuer = p_issuer and report.author_id = p_actor) then return denied; end if;
    select * into plot from farm_private.fields where id = report.field_id for share;
    if not farm_private.has_field_grant(p_issuer, p_actor, 'farm.field_reports.review', plot.id, plot.production_point_id)
    then return denied; end if;
    review_decision := p_payload->>'decision';
    review_reason := nullif(btrim(p_payload->>'reason'), '');
    if review_decision is null or review_decision not in ('approved', 'flagged')
      or jsonb_typeof(p_payload->'expectedVersion') is distinct from 'number'
      or (p_payload ? 'reason' and jsonb_typeof(p_payload->'reason') <> 'string')
      or (review_decision = 'flagged' and review_reason is null) or length(review_reason) > 500
    then return validation; end if;
    if p_payload->'expectedVersion' <> '1'::jsonb
      or exists (select from farm_private.field_report_reviews where report_id = report.id)
    then return conflict; end if;
    insert into farm_private.field_report_reviews (report_id, reviewer_issuer, reviewer_id, decision, reason, correlation_id)
      values (report.id, p_issuer, p_actor, review_decision, review_reason, p_correlation);
    insert into farm_private.field_report_audit (report_id, actor_issuer, actor_id, operation, correlation_id)
      values (report.id, p_issuer, p_actor, p_operation, p_correlation);
    return jsonb_build_object('id', report.id, 'reviewStatus', review_decision, 'version', 2, 'reason', review_reason);
  end if;

  if p_operation in ('field_reports.list_own', 'field_reports.review_queue') then
    page_number := coalesce((p_payload->>'page')::integer, 1);
    if page_number not between 1 and 10000 then return validation; end if;
    if p_operation = 'field_reports.review_queue' then
      if not exists (
        select from farm_private.membership_grants
        where issuer = p_issuer and user_id = p_actor
          and permission = 'farm.field_reports.review' and revoked_at is null
      ) then return denied; end if;
      point_filter := (p_payload->>'point')::uuid;
      field_filter := (p_payload->>'field')::uuid;
      type_filter := p_payload->>'type';
      status_filter := coalesce(p_payload->>'status', 'pending_review');
      if status_filter not in ('pending_review', 'approved', 'flagged', 'all')
        or (type_filter is not null and type_filter not in ('harvest', 'inspection', 'planting', 'issue'))
      then return validation; end if;
    else
      since_time := (p_payload->>'since')::timestamptz;
    end if;

    return coalesce((select jsonb_agg(item order by received_at desc, report_id) from (
      select r.received_at, r.id as report_id, jsonb_build_object(
        'id', r.id, 'shortId', left(r.id::text, 8), 'fieldId', r.field_id, 'fieldCode', f.code,
        'productionPointId', f.production_point_id, 'productionPointCode', p.code, 'type', r.report_type, 'data', r.data,
        'authorId', r.author_id, 'capturedAt', r.captured_at, 'receivedAt', r.received_at,
        'reviewStatus', coalesce(v.decision, 'pending_review'), 'version', case when v.report_id is null then 1 else 2 end,
        'reason', v.reason, 'reviewedAt', v.reviewed_at, 'lateReport', r.late_report
      ) as item
      from farm_private.field_reports r
      join farm_private.fields f on f.id = r.field_id
      join public.production_points p on p.id = f.production_point_id
      left join farm_private.field_report_reviews v on v.report_id = r.id
      where case when p_operation = 'field_reports.list_own' then
        r.author_issuer = p_issuer and r.author_id = p_actor
        and farm_private.has_field_grant(p_issuer, p_actor, 'farm.field_reports.read', f.id, f.production_point_id)
        and (since_time is null or greatest(r.received_at, v.reviewed_at) >= since_time)
      else
        farm_private.has_field_grant(p_issuer, p_actor, 'farm.field_reports.review', f.id, f.production_point_id)
        and (point_filter is null or f.production_point_id = point_filter)
        and (field_filter is null or f.id = field_filter)
        and (type_filter is null or r.report_type = type_filter)
        and (status_filter = 'all' or coalesce(v.decision, 'pending_review') = status_filter)
      end
      order by r.received_at desc, r.id limit 50 offset (page_number - 1) * 50
    ) matches), '[]'::jsonb);
  end if;

  return validation;
exception when invalid_text_representation or numeric_value_out_of_range or invalid_datetime_format or datetime_field_overflow then
  return validation;
end;
$$;

revoke all on function public.tcms3_production(text, uuid, boolean, text, jsonb, uuid) from public, anon, authenticated;
grant execute on function public.tcms3_production(text, uuid, boolean, text, jsonb, uuid) to service_role;
