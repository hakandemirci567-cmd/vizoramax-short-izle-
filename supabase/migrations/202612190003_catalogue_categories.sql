-- Add the catalogue category field used by the current VizoraMax Short catalogue UI.
-- Existing rows receive the same default category used by the prototype.

alter table public.series
  add column if not exists category text not null default 'Dram';

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'series_category_allowed'
      and conrelid = 'public.series'::regclass
  ) then
    alter table public.series
      add constraint series_category_allowed
      check (category in ('Aksiyon', 'Romantik', 'Fantastik', 'Dram', 'Tarihî', 'Gizem', 'İntikam'));
  end if;
end;
$$;

create index if not exists idx_series_category_status
  on public.series(category, status, published_at desc);
