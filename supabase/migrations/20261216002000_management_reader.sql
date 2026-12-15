create function public.tcms3_management_read(
 p_issuer text,p_actor uuid,p_global_locked boolean,p_operation text,p_payload jsonb,p_correlation uuid
) returns jsonb language plpgsql security definer set search_path='' as $$
declare access_info jsonb;
begin
 if p_global_locked is distinct from false then return jsonb_build_object('error','GLOBAL_LOCKED'); end if;
 if p_operation='access.status' then
   access_info:=public.tcms3_dispatch(p_issuer,p_actor,false,'access.status','{}',p_correlation);
   if access_info->>'state'='approved' or access_info ? 'error' then return access_info;end if;
   return access_info||jsonb_build_object('state','approved','permissions',jsonb_build_array('farm.points.read'));
 elsif p_operation='points.read' then
   return coalesce((select jsonb_agg(jsonb_build_object('code',code,'name',name) order by code) from public.production_points),'[]'::jsonb);
 end if;
 return jsonb_build_object('error','ACCESS_DENIED');
end $$;
revoke all on function public.tcms3_management_read(text,uuid,boolean,text,jsonb,uuid) from public,anon,authenticated;
grant execute on function public.tcms3_management_read(text,uuid,boolean,text,jsonb,uuid) to service_role;
