grant update on public.partner_applications to authenticated;

-- Create the admin review implementation before the later migration moves it
-- into app_private and replaces this public entry point with an invoker wrapper.

create or replace function public.admin_review_partner_application(
  p_application_id uuid,
  p_decision text,
  p_review_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_admin_id uuid := auth.uid();
  v_application public.partner_applications%rowtype;
  v_profile_id uuid;
begin
  if v_admin_id is null
     or not app_private.is_admin()
     or coalesce(auth.jwt() ->> 'aal', 'aal1') <> 'aal2' then
    raise exception 'Yönetici yetkisi ve MFA doğrulaması gereklidir.'
      using errcode = '42501';
  end if;

  if p_decision is null or p_decision not in ('approved', 'rejected') then
    raise exception 'Geçersiz karar.';
  end if;

  select * into v_application
  from public.partner_applications
  where id = p_application_id
  for update;

  if not found then
    raise exception 'Başvuru bulunamadı.';
  end if;

  if v_application.application_status not in ('pending', 'under_review') then
    raise exception 'Bu başvuru daha önce sonuçlandırılmış.';
  end if;

  if p_decision = 'approved' then
    insert into public.producer_profiles
      (user_id, studio_name, contact_email, legal_name, account_status, verification_notes, verified_at, verified_by)
    values
      (v_application.user_id, v_application.studio_name, v_application.contact_email,
       v_application.legal_name, 'active', nullif(btrim(p_review_note), ''), now(), v_admin_id)
    returning id into v_profile_id;

    update public.partner_applications
    set application_status = 'approved',
        reviewed_at = now(),
        reviewed_by = v_admin_id,
        review_note = nullif(btrim(p_review_note), ''),
        updated_at = now()
    where id = p_application_id;
  else
    update public.partner_applications
    set application_status = 'rejected',
        reviewed_at = now(),
        reviewed_by = v_admin_id,
        review_note = nullif(btrim(p_review_note), ''),
        updated_at = now()
    where id = p_application_id;
  end if;

  return jsonb_build_object(
    'application_id', p_application_id,
    'decision', p_decision,
    'producer_profile_id', v_profile_id
  );
end;
$function$;

revoke all on function public.admin_review_partner_application(uuid, text, text) from public, anon, authenticated;
grant execute on function public.admin_review_partner_application(uuid, text, text) to authenticated;
comment on function public.admin_review_partner_application(uuid, text, text) is
'Admin-only partner application decision. Requires app_private.is_admin() and AAL2; approval creates an active producer profile atomically.';
