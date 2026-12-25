import { publicSupabase } from './supabase-client.js';

// Only active, currently scheduled campaigns are eligible for free-member breaks.
export async function getActiveAd() {
  const now = new Date().toISOString();
  const { data, error } = await publicSupabase
    .from('ad_campaigns')
    .select('id,name,media_url,click_url,weight')
    .eq('active', true)
    .or(`starts_at.is.null,starts_at.lte.${now}`)
    .or(`ends_at.is.null,ends_at.gt.${now}`)
    .order('weight', { ascending: false })
    .limit(25);

  if (error) {
    console.warn('Ad campaign lookup failed; playback will continue without an ad.', error);
    return null;
  }

  const campaigns = (data ?? []).filter((item) => {
    if (typeof item.media_url !== 'string') return false;
    try {
      const url = new URL(item.media_url);
      return url.protocol === 'https:' || url.protocol === 'http:';
    } catch {
      return false;
    }
  });
  if (!campaigns.length) return null;

  const totalWeight = campaigns.reduce((sum, item) => sum + Math.max(1, Number(item.weight) || 1), 0);
  let pick = Math.random() * totalWeight;
  for (const campaign of campaigns) {
    pick -= Math.max(1, Number(campaign.weight) || 1);
    if (pick < 0) return campaign;
  }
  return campaigns[0];
}
