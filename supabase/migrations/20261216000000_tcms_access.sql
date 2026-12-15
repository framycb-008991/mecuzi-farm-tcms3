create schema farm_private;
revoke all on schema farm_private from public, anon, authenticated;

create table farm_private.memberships (
  issuer text not null,
  user_id uuid not null,
  state text not null check (state in ('pending', 'approved', 'rejected', 'suspended', 'revoked')),
  role text check (role in ('reader', 'administrator')),
  owner_binding boolean not null default false,
  version integer not null default 1,
  primary key (issuer, user_id),
  check (state <> 'approved' or role is not null),
  check (not owner_binding or (state = 'approved' and role = 'administrator'))
);
create unique index one_farm_owner on farm_private.memberships (owner_binding) where owner_binding;

create table farm_private.access_audit (
  id bigint generated always as identity primary key,
  actor_issuer text not null,
  actor_id uuid not null,
  target_id uuid not null,
  module text not null default 'TCMS3',
  action text not null,
  result text not null,
  reason text,
  version integer,
  correlation_id uuid not null,
  occurred_at timestamptz not null default now()
);

create function public.tcms3_dispatch(
  p_issuer text, p_actor uuid, p_global_locked boolean, p_operation text,
  p_payload jsonb, p_correlation uuid
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  member farm_private.memberships%rowtype;
  target farm_private.memberships%rowtype;
  target_id uuid;
  next_state text;
  next_role text;
  decision_reason text;
  changed_version integer;
begin
  select * into member from farm_private.memberships where issuer = p_issuer and user_id = p_actor;
  if p_global_locked is distinct from false and member.owner_binding is distinct from true then
    return jsonb_build_object('error', 'GLOBAL_LOCKED');
  end if;

  if p_operation = 'access.request' and member.state is null then
    insert into farm_private.memberships (issuer, user_id, state) values (p_issuer, p_actor, 'pending')
      on conflict do nothing returning version into changed_version;
    if changed_version is not null then
      insert into farm_private.access_audit (actor_issuer, actor_id, target_id, action, result, version, correlation_id)
      values (p_issuer, p_actor, p_actor, p_operation, 'pending', changed_version, p_correlation);
    end if;
    select * into member from farm_private.memberships where issuer = p_issuer and user_id = p_actor;
  end if;

  if p_operation in ('access.status', 'access.request') then
    return jsonb_build_object('module', 'TCMS3', 'state', coalesce(member.state, 'none'),
      'version', coalesce(member.version, 0), 'checkedAt', statement_timestamp(), 'permissions',
      case when member.state = 'approved' and member.role = 'administrator' then
        jsonb_build_array('farm.points.read', 'farm.access.review', 'farm.access.decide')
      when member.state = 'approved' and member.role = 'reader' then jsonb_build_array('farm.points.read')
      else '[]'::jsonb end);
  end if;

  if member.state is distinct from 'approved' then
    return jsonb_build_object('error', case when member.state = 'pending' then 'ACCESS_PENDING' else 'ACCESS_DENIED' end);
  end if;
  if p_operation = 'points.read' then
    return coalesce((select jsonb_agg(jsonb_build_object('code', code, 'name', name) order by code)
      from public.production_points), '[]'::jsonb);
  end if;
  if member.role <> 'administrator' then return jsonb_build_object('error', 'ACCESS_DENIED'); end if;
  if p_operation = 'access.review' then
    return coalesce((select jsonb_agg(row_data) from (
      select user_id, state, version from farm_private.memberships
      where issuer = p_issuer and state = 'pending' order by user_id limit 100
    ) row_data), '[]'::jsonb);
  end if;
  if p_operation <> 'access.decide' then return jsonb_build_object('error', 'VALIDATION_ERROR'); end if;

  target_id := (p_payload->>'userId')::uuid;
  next_state := p_payload->>'state';
  next_role := p_payload->>'role';
  decision_reason := btrim(p_payload->>'reason');
  if target_id is null or next_state is null or next_state not in ('approved', 'rejected', 'suspended', 'revoked')
    or decision_reason is null or length(decision_reason) not between 1 and 500
    or (next_state = 'approved' and next_role is distinct from 'reader' and next_role is distinct from 'administrator')
    or p_payload->>'version' is null then return jsonb_build_object('error', 'VALIDATION_ERROR'); end if;
  if target_id = p_actor then return jsonb_build_object('error', 'ACCESS_DENIED'); end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_issuer, 0));
  select * into member from farm_private.memberships where issuer = p_issuer and user_id = p_actor;
  if member.state is distinct from 'approved' or member.role is distinct from 'administrator'
    or (p_global_locked and not member.owner_binding) then return jsonb_build_object('error', 'ACCESS_DENIED'); end if;
  select * into target from farm_private.memberships where issuer = p_issuer and user_id = target_id for update;
  if not found or target.owner_binding then return jsonb_build_object('error', 'ACCESS_DENIED'); end if;
  if not member.owner_binding and (next_role = 'administrator' or target.role = 'administrator') then
    return jsonb_build_object('error', 'ACCESS_DENIED');
  end if;
  if target.version <> (p_payload->>'version')::integer then return jsonb_build_object('error', 'CONFLICT'); end if;
  if (next_state = 'rejected' and target.state <> 'pending')
    or (next_state in ('suspended', 'revoked') and target.state <> 'approved') then
    return jsonb_build_object('error', 'CONFLICT');
  end if;
  update farm_private.memberships set state = next_state,
    role = case when next_state = 'approved' then next_role else null end, version = version + 1
    where issuer = p_issuer and user_id = target_id returning version into changed_version;
  insert into farm_private.access_audit (actor_issuer, actor_id, target_id, action, result, reason, version, correlation_id)
  values (p_issuer, p_actor, target_id, p_operation, next_state, decision_reason, changed_version, p_correlation);
  return jsonb_build_object('state', next_state, 'version', changed_version);
exception when invalid_text_representation or numeric_value_out_of_range then
  return jsonb_build_object('error', 'VALIDATION_ERROR');
end;
$$;

revoke all on function public.tcms3_dispatch(text, uuid, boolean, text, jsonb, uuid) from public, anon, authenticated;
grant execute on function public.tcms3_dispatch(text, uuid, boolean, text, jsonb, uuid) to service_role;
