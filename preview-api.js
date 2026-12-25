import { supabase } from './supabase-client.js';
import { getVerifiedUser } from './account-api.js';

// Private development preview: the Edge Function enforces admin + MFA.
export async function getPrivatePreviewPlaybackUrl(playbackId) {
  if (!playbackId) throw new Error('Playback ID gereklidir.');
  await getVerifiedUser();
  const { data, error } = await supabase.functions.invoke('get-preview-playback-url', {
    body: { playback_id: playbackId },
  });
  if (error) throw new Error(error.message || 'Güvenli ön izleme bağlantısı alınamadı.');
  if (!data?.playbackUrl || data.previewOnly !== true) {
    throw new Error(data?.error || 'Ön izleme bağlantısı oluşturulamadı.');
  }
  return data;
}
