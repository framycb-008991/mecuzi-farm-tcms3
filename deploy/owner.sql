-- Run manually only in the approved Farm project after confirming the Portal identity.
begin;
do $$
declare
  uid constant uuid := 'd053b3a4-72fb-484e-8a76-20a911f5875e';
  src constant text := 'https://yvrrfedbaugqfgrvnmar.supabase.co/auth/v1';
begin
  lock table farm_private.memberships in share row exclusive mode;
  if exists(select 1 from farm_private.memberships where issuer=src and user_id=uid and owner_binding) then return; end if;
  if exists(select 1 from farm_private.memberships where owner_binding or user_id=uid) then
    raise exception 'Existing owner or membership requires review. No changes made.';
  end if;
  insert into farm_private.memberships(issuer,user_id,state,role,owner_binding)
  values(src,uid,'approved','administrator',true);
  insert into farm_private.access_audit(actor_issuer,actor_id,target_id,action,result,reason,version,correlation_id)
  values('database-maintenance:' || session_user,'00000000-0000-0000-0000-000000000000',uid,'owner.bootstrap','approved','Farm owner verified Portal mapping',1,gen_random_uuid());
end $$;
commit;
