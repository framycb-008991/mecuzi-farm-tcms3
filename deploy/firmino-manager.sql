-- Farm owner only. Run in qkcqjaihdrrmrkmgiejy after verifying framycb@gmail.com.
-- Assign the existing Farm administrator role only. Preserve protected and revoked accounts.
begin;
do $$
declare
  uid constant uuid := 'cb179e7c-5fb4-4310-ba12-d89cd63766ab';
  src constant text := 'https://yvrrfedbaugqfgrvnmar.supabase.co/auth/v1';
  m farm_private.memberships%rowtype;
  v integer;
begin
  lock table farm_private.memberships in share row exclusive mode;
  select * into m from farm_private.memberships where issuer=src and user_id=uid;
  if found then
    if m.state='approved' and m.role='administrator' then return; end if;
    if m.owner_binding or m.state not in ('pending','approved') then
      raise exception 'Protected or previously denied membership. Review manually.';
    end if;
    update farm_private.memberships set state='approved',role='administrator',version=version+1
     where issuer=src and user_id=uid returning version into v;
  else
    insert into farm_private.memberships(issuer,user_id,state,role,owner_binding)
      values(src,uid,'approved','administrator',false) returning version into v;
  end if;
  insert into farm_private.access_audit(actor_issuer,actor_id,target_id,action,result,reason,version,correlation_id)
    values('database-maintenance:'||session_user,'00000000-0000-0000-0000-000000000000',uid,
    'administrator.bootstrap','approved','Initial Mecuzi Farm manager approved by Portal owner',v,gen_random_uuid());
end $$;
commit;
select user_id,state,role,owner_binding from farm_private.memberships
 where issuer='https://yvrrfedbaugqfgrvnmar.supabase.co/auth/v1' and user_id='cb179e7c-5fb4-4310-ba12-d89cd63766ab';
