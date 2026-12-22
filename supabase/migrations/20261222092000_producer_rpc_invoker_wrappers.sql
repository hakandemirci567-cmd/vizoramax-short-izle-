-- Move privileged producer implementations to the non-exposed schema.
alter function public.producer_create_episode(uuid, integer, text, text, integer) set schema app_private;
alter function public.producer_create_series(text, text, text, text, text) set schema app_private;
alter function public.producer_submit_episode_for_review(uuid) set schema app_private;
alter function public.producer_submit_series_for_review(uuid) set schema app_private;
alter function public.producer_update_episode_draft(uuid, integer, text, text, integer) set schema app_private;
alter function public.producer_update_series_draft(uuid, text, text, text, text, text) set schema app_private;

revoke all on function app_private.producer_create_episode(uuid, integer, text, text, integer) from public, anon;
revoke all on function app_private.producer_create_series(text, text, text, text, text) from public, anon;
revoke all on function app_private.producer_submit_episode_for_review(uuid) from public, anon;
revoke all on function app_private.producer_submit_series_for_review(uuid) from public, anon;
revoke all on function app_private.producer_update_episode_draft(uuid, integer, text, text, integer) from public, anon;
revoke all on function app_private.producer_update_series_draft(uuid, text, text, text, text, text) from public, anon;

grant execute on function app_private.producer_create_episode(uuid, integer, text, text, integer) to authenticated;
grant execute on function app_private.producer_create_series(text, text, text, text, text) to authenticated;
grant execute on function app_private.producer_submit_episode_for_review(uuid) to authenticated;
grant execute on function app_private.producer_submit_series_for_review(uuid) to authenticated;
grant execute on function app_private.producer_update_episode_draft(uuid, integer, text, text, integer) to authenticated;
grant execute on function app_private.producer_update_series_draft(uuid, text, text, text, text, text) to authenticated;

create or replace function public.producer_create_episode(
  p_series_id uuid, p_episode_number integer, p_title text,
  p_synopsis text default null, p_duration_seconds integer default null
) returns uuid language sql security invoker set search_path = ''
as $wrapper$ select app_private.producer_create_episode($1,$2,$3,$4,$5); $wrapper$;

create or replace function public.producer_create_series(
  p_title text, p_slug text, p_synopsis text default null,
  p_category text default null, p_original_language text default 'tr'
) returns uuid language sql security invoker set search_path = ''
as $wrapper$ select app_private.producer_create_series($1,$2,$3,$4,$5); $wrapper$;

create or replace function public.producer_submit_episode_for_review(
  p_episode_id uuid
) returns void language sql security invoker set search_path = ''
as $wrapper$ select app_private.producer_submit_episode_for_review($1); $wrapper$;

create or replace function public.producer_submit_series_for_review(
  p_series_id uuid
) returns void language sql security invoker set search_path = ''
as $wrapper$ select app_private.producer_submit_series_for_review($1); $wrapper$;

create or replace function public.producer_update_episode_draft(
  p_episode_id uuid, p_episode_number integer, p_title text,
  p_synopsis text default null, p_duration_seconds integer default null
) returns void language sql security invoker set search_path = ''
as $wrapper$ select app_private.producer_update_episode_draft($1,$2,$3,$4,$5); $wrapper$;

create or replace function public.producer_update_series_draft(
  p_series_id uuid, p_title text, p_slug text, p_synopsis text default null,
  p_category text default null, p_original_language text default 'tr'
) returns void language sql security invoker set search_path = ''
as $wrapper$ select app_private.producer_update_series_draft($1,$2,$3,$4,$5,$6); $wrapper$;

revoke all on function public.producer_create_episode(uuid, integer, text, text, integer) from public, anon, authenticated;
revoke all on function public.producer_create_series(text, text, text, text, text) from public, anon, authenticated;
revoke all on function public.producer_submit_episode_for_review(uuid) from public, anon, authenticated;
revoke all on function public.producer_submit_series_for_review(uuid) from public, anon, authenticated;
revoke all on function public.producer_update_episode_draft(uuid, integer, text, text, integer) from public, anon, authenticated;
revoke all on function public.producer_update_series_draft(uuid, text, text, text, text, text) from public, anon, authenticated;

grant execute on function public.producer_create_episode(uuid, integer, text, text, integer) to authenticated;
grant execute on function public.producer_create_series(text, text, text, text, text) to authenticated;
grant execute on function public.producer_submit_episode_for_review(uuid) to authenticated;
grant execute on function public.producer_submit_series_for_review(uuid) to authenticated;
grant execute on function public.producer_update_episode_draft(uuid, integer, text, text, integer) to authenticated;
grant execute on function public.producer_update_series_draft(uuid, text, text, text, text, text) to authenticated;
