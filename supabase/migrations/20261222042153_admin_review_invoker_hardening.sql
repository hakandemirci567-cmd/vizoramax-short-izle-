-- Keep the public RPC callable by authenticated users while moving privileged
-- execution into the non-exposed app_private schema. The private implementation
-- performs the admin-role and MFA AAL2 checks before changing application state.

alter function public.admin_review_partner_application(uuid, text, text)
  set schema app_private;

revoke all on function app_private.admin_review_partner_application(uuid, text, text)
  from public, anon;
grant execute on function app_private.admin_review_partner_application(uuid, text, text)
  to authenticated;

create or replace function public.admin_review_partner_application(
  p_application_id uuid,
  p_decision text,
  p_review_note text default null
)
returns jsonb
language sql
security invoker
set search_path = ''
as $wrapper$
  select app_private.admin_review_partner_application(
    p_application_id, p_decision, p_review_note
  );
$wrapper$;

revoke all on function public.admin_review_partner_application(uuid, text, text)
  from public, anon, authenticated;
grant execute on function public.admin_review_partner_application(uuid, text, text)
  to authenticated;

comment on function public.admin_review_partner_application(uuid, text, text) is
'Invokers-rights PostgREST wrapper. Delegates to non-exposed app_private implementation, which requires admin role and MFA AAL2.';

drop policy if exists producer_profiles_owner_admin_read on public.producer_profiles;
create policy producer_profiles_owner_admin_read
on public.producer_profiles
for select
to authenticated
using (
  user_id = (select auth.uid())
  or (
    app_private.is_admin()
    and (select auth.jwt() ->> 'aal') = 'aal2'
  )
);
