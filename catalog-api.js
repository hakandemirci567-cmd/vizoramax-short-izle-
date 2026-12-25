import { publicSupabase } from './supabase-client.js';

const SERIES_FIELDS = 'id,slug,title,synopsis,poster_path,category,status,sort_order,content_type,original_language';
const EPISODE_FIELDS = 'id,series_id,episode_number,title,synopsis,duration_seconds,status,published_at';

export async function getPublishedSeries() {
  const { data, error } = await publicSupabase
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

  const { data, error } = await publicSupabase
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
    publicSupabase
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

async function getSignedPosterUrls(paths) {
  const requested = [...new Set(paths.filter((path) =>
    typeof path === 'string' && path.length > 0 && !/^https?:\\/\\//i.test(path)
  ))];
  if (!requested.length) return {};

  const { data, error } = await publicSupabase.functions.invoke('get-public-artwork-urls', {
    body: { paths: requested },
  });
  if (error || !data?.artwork) {
    console.warn('Poster artwork could not be signed; catalogue metadata remains available.', error);
    return {};
  }
  return data.artwork;
}

export function publicPosterUrl(path, signedUrls = {}) {
  if (!path) return null;
  if (/^https?:\\/\\//i.test(path)) return path;
  return signedUrls[path] ?? null;
}

// Load the public catalogue and its published episode metadata for the existing UI.
export async function getPublishedCatalog() {
  const series = await getPublishedSeries();
  const [episodesBySeries, signedPosters] = await Promise.all([
    Promise.all(series.map((row) => getPublishedEpisodes(row.id))),
    getSignedPosterUrls(series.map((row) => row.poster_path)),
  ]);

  return series.map((row, index) => ({
    ...row,
    poster_url: publicPosterUrl(row.poster_path, signedPosters),
    episodes: episodesBySeries[index],
  }));
}
