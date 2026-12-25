import { supabase } from './supabase-client.js';
import { getVerifiedUser } from './account-api.js';

export async function getPlaybackUrl(episodeId) {
  if (!episodeId) throw new Error('Bölüm kimliği gereklidir.');
  await getVerifiedUser();

  const { data, error } = await supabase.functions.invoke('get-playback-url', {
    body: { episode_id: episodeId },
  });

  if (error) throw new Error(error.message || 'Güvenli video bağlantısı alınamadı.');
  if (!data?.playbackUrl) throw new Error(data?.error || 'Güvenli video bağlantısı oluşturulamadı.');
  return data;
}
