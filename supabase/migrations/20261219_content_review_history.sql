-- VizoraMax Short: içerik inceleme geçmişi ve durum denetimi
-- Bu migration GitHub'a eklenir; Supabase üzerinde kendiliğinden uygulanmaz.
-- İçerik durumlarının her değişimini değiştirilemez inceleme geçmişinde saklar.

create table if not exists public.content_review_events (
  id bigint generated always as identity primary key,
  entity_type text not null check (entity_type in ('series', 'episode')),
  entity_id uuid not null,
  series_id uuid references public.series(id) on delete set null,
  producer_id uuid references public.producer_profiles(id) on delete set null,
  from_status text,
  to_status text not null check (to_status in ('draft', 'review', 'published', 'archived')),
  event_type text not null check (
    event_type in ('submitted', 'approved_published', 'returned_to_draft', 'archived', 'status_changed')
  ),
  actor_user_id uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index if not exists idx_content_review_entity_time
  on public.content_review_events(entity_type, entity_id, created_at desc);
create index if not exists idx_content_review_producer_time
  on public.content_review_events(producer_id, created_at desc);
create index if not exists idx_content_review_queue
  on public.series(status, updated_at desc);

alter table public.content_review_events enable row level security;

drop policy if exists content_review_events_admin_read on public.content_review_events;
create policy content_review_events_admin_read
  on public.content_review_events
  for select to authenticated
  using (public.is_admin());

-- Kayıtlar istemci tarafından eklenemez, değiştirilemez veya silinemez.
revoke insert, update, delete, truncate, references, trigger
  on public.content_review_events from anon, authenticated;
grant select on public.content_review_events to authenticated;

create or replace function public.log_content_status_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_entity_type text;
  v_entity_id uuid;
  v_series_id uuid;
  v_producer_id uuid;
  v_from_status text;
  v_to_status text;
  v_event_type text;
begin
  v_entity_type := tg_table_name;
  v_entity_id := new.id;
  v_to_status := new.status;

  if tg_op = 'INSERT' then
    v_from_status := null;
  else
    v_from_status := old.status;
    if v_from_status is not distinct from v_to_status then
      return new;
    end if;
  end if;

  if v_entity_type = 'series' then
    v_series_id := new.id;
    v_producer_id := new.producer_id;
  else
    v_series_id := new.series_id;
    select s.producer_id into v_producer_id
    from public.series s
    where s.id = new.series_id;
  end if;

  v_event_type := case
    when v_to_status = 'review' then 'submitted'
    when v_to_status = 'published' then 'approved_published'
    when v_to_status = 'draft' and v_from_status = 'review' then 'returned_to_draft'
    when v_to_status = 'archived' then 'archived'
    else 'status_changed'
  end;

  insert into public.content_review_events (
    entity_type, entity_id, series_id, producer_id,
    from_status, to_status, event_type, actor_user_id
  ) values (
    v_entity_type, v_entity_id, v_series_id, v_producer_id,
    v_from_status, v_to_status, v_event_type, auth.uid()
  );

  return new;
end;
$$;

drop trigger if exists trg_series_status_review_log on public.series;
create trigger trg_series_status_review_log
  after insert or update of status on public.series
  for each row execute function public.log_content_status_change();

drop trigger if exists trg_episodes_status_review_log on public.episodes;
create trigger trg_episodes_status_review_log
  after insert or update of status on public.episodes
  for each row execute function public.log_content_status_change();

comment on table public.content_review_events is
  'Append-only history of series and episode status transitions; writes occur through database triggers only.';
