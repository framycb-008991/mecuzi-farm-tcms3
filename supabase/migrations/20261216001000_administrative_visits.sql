create table farm_private.visits (
  id uuid primary key default gen_random_uuid(),
  visitor_name text not null check (length(btrim(visitor_name)) between 1 and 120),
  affiliation text check (length(affiliation) <= 120),
  visited_on date not null,
  actor_issuer text not null,
  actor_id uuid not null,
  request_id uuid not null,
  unique (actor_issuer, actor_id, request_id)
);

create function public.tcms3_visits(
  p_issuer text, p_actor uuid, p_global_locked boolean, p_operation text,
  p_payload jsonb, p_correlation uuid
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  access_row farm_private.memberships%rowtype;
  name_input text;
  affiliation_input text;
  date_input date;
  request_id_input uuid;
  visit_id uuid;
begin
  select * into access_row from farm_private.memberships where issuer = p_issuer and user_id = p_actor;
  if p_global_locked is distinct from false and access_row.owner_binding is distinct from true then
    return jsonb_build_object('error', 'GLOBAL_LOCKED');
  end if;
  if access_row.state is distinct from 'approved' or access_row.role is distinct from 'administrator' then
    return jsonb_build_object('error', 'ACCESS_DENIED');
  end if;
  if p_operation = 'visits.read' then
    return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'visitorName', visitor_name,
      'affiliation', affiliation, 'visitedOn', visited_on) order by visited_on desc, id desc)
      from (select * from farm_private.visits order by visited_on desc, id desc limit 100) recent), '[]'::jsonb);
  end if;
  if p_operation is distinct from 'visits.create' then return jsonb_build_object('error', 'VALIDATION_ERROR'); end if;
  name_input := btrim(p_payload->>'visitorName');
  affiliation_input := nullif(btrim(p_payload->>'affiliation'), '');
  date_input := (p_payload->>'visitedOn')::date;
  request_id_input := (p_payload->>'requestId')::uuid;
  if name_input is null or length(name_input) not between 1 and 120 or length(affiliation_input) > 120
    or date_input is null or not isfinite(date_input) or request_id_input is null then
    return jsonb_build_object('error', 'VALIDATION_ERROR');
  end if;
  insert into farm_private.visits (visitor_name, affiliation, visited_on, actor_issuer, actor_id, request_id)
  values (name_input, affiliation_input, date_input, p_issuer, p_actor, request_id_input)
  on conflict (actor_issuer, actor_id, request_id) do nothing returning id into visit_id;
  if visit_id is not null then
    insert into farm_private.access_audit (actor_issuer, actor_id, target_id, action, result, correlation_id)
    values (p_issuer, p_actor, visit_id, p_operation, 'created', p_correlation);
  end if;
  return jsonb_build_object('saved', true);
exception when invalid_text_representation or invalid_datetime_format or datetime_field_overflow then
  return jsonb_build_object('error', 'VALIDATION_ERROR');
end;
$$;

revoke all on function public.tcms3_visits(text, uuid, boolean, text, jsonb, uuid) from public, anon, authenticated;
grant execute on function public.tcms3_visits(text, uuid, boolean, text, jsonb, uuid) to service_role;
