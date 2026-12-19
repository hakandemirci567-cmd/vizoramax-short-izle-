-- Rate limiting for the server-side episode heartbeat endpoint.
-- Only service_role can consume limits or inspect this table.

create table if not exists public.episode_view_rate_limits (
  key_hash text not null,
  window_start timestamptz not null,
  hit_count integer not null default 0 check (hit_count >= 0),
  primary key (key_hash, window_start)
);

alter table public.episode_view_rate_limits enable row level security;
revoke all on public.episode_view_rate_limits from anon, authenticated;

create or replace function public.consume_episode_view_rate_limit(
  p_key_hash text,
  p_max_hits integer default 60
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_window timestamptz := date_trunc('minute', now());
  v_hits integer;
begin
  if p_key_hash is null or length(p_key_hash) <> 64
     or p_key_hash !~ '^[0-9a-f]{64}$'
     or p_max_hits < 1 or p_max_hits > 300 then
    return false;
  end if;

  insert into public.episode_view_rate_limits(key_hash, window_start, hit_count)
  values (p_key_hash, v_window, 1)
  on conflict (key_hash, window_start) do update
    set hit_count = public.episode_view_rate_limits.hit_count + 1
  returning hit_count into v_hits;

  return v_hits <= p_max_hits;
end;
$$;

revoke all on function public.consume_episode_view_rate_limit(text, integer) from public, anon, authenticated;
grant execute on function public.consume_episode_view_rate_limit(text, integer) to service_role;

create or replace function public.cleanup_episode_view_rate_limits()
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_deleted bigint;
begin
  delete from public.episode_view_rate_limits
  where window_start < now() - interval '2 hours';
  get diagnostics v_deleted = row_count;
  return v_deleted;
end;
$$;

revoke all on function public.cleanup_episode_view_rate_limits() from public, anon, authenticated;
grant execute on function public.cleanup_episode_view_rate_limits() to service_role;
