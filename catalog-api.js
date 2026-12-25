import { supabase } from './supabase-client.js';

const SERIES_FIELDS = 'id,slug,title,synopsis,poster_path,category,status,sort_order,content_type,original_language';
const EPISODE_FIELDS = 'id,series_id,episode_number,title,synopsis,duration_seconds,status,published_at';

export async function getPublishedSeries() {
  const { data, error } = await supabase
    .from('series')
    .select(SERIES_FIELDS)
    .eq('status', 'published')
    .order('sort_order', { ascending: true })
    .order('title', { ascending: true });

  if (error) throw new Error('Dizi kataloğu yüklenemedi: ' + error.message);
  return data ?? [];
}

export async function getPublishedEpisodes(seriesId) {
  if (!seriesId) throw new Error('Dizi kimliği gerekli.');

  const { data, error } = await supabase
    .from('episodes')
    .select(EPISODE_FIELDS)
    .eq('series_id', seriesId)
    .eq('status', 'published')
    .order('episode_number', { ascending: true });

  if (error) throw new Error('Bölümler yüklenemedi: ' + error.message);
  return data ?? [];
}

export async function getPublishedSeriesWithEpisodes(seriesId) {
  const [seriesResult, episodes] = await Promise.all([
    supabase
      .from('series')
      .select(SERIES_FIELDS)
      .eq('id', seriesId)
      .eq('status', 'published')
      .maybeSingle(),
    getPublishedEpisodes(seriesId),
  ]);

  if (seriesResult.error) throw new Error('Dizi bilgisi yüklenemedi: ' + seriesResult.error.message);
  if (!seriesResult.data) return null;
  return { ...seriesResult.data, episodes };
}
