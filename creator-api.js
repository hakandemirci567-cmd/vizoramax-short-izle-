import { supabase } from './supabase-client.js';
import { getVerifiedUser } from './account-api.js';

export async function submitPartnerApplication({ legalName, studioName, email, website }) {
  const user = await getVerifiedUser();
  if (!user) throw new Error('Başvuru göndermek için giriş yapmalısınız.');

  const cleanStudio = String(studioName ?? '').trim();
  const cleanLegal = String(legalName ?? '').trim();
  const cleanEmail = String(email ?? '').trim().toLowerCase();
  const cleanWebsite = String(website ?? '').trim();

  if (cleanStudio.length < 2 || cleanStudio.length > 160) {
    throw new Error('Stüdyo adı 2–160 karakter arasında olmalıdır.');
  }
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanEmail)) {
    throw new Error('Geçerli bir iletişim e-postası girin.');
  }

  let websiteUrl = null;
  if (cleanWebsite) {
    try {
      const parsed = new URL(cleanWebsite);
      if (!['http:', 'https:'].includes(parsed.protocol)) throw new Error();
      websiteUrl = parsed.toString();
    } catch {
      throw new Error('Web sitesi http:// veya https:// ile başlayan geçerli bir adres olmalıdır.');
    }
  }

  const { data: existing, error: existingError } = await supabase
    .from('partner_applications')
    .select('id,application_status,created_at')
    .eq('user_id', user.id)
    .maybeSingle();
  if (existingError) throw existingError;
  if (existing) return { existing: true, status: existing.application_status, application: existing };

  const { data, error } = await supabase
    .from('partner_applications')
    .insert({
      user_id: user.id,
      studio_name: cleanStudio,
      legal_name: cleanLegal || null,
      contact_email: cleanEmail,
      website_url: websiteUrl,
      application_status: 'pending',
    })
    .select('id,application_status,created_at')
    .single();

  if (error) throw error;
  return { existing: false, status: data.application_status, application: data };
}
