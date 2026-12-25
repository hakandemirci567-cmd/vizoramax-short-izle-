import { supabase } from './supabase-client.js';

const APP_AUTH_REDIRECT_URL = 'https://hakandemirci567-cmd.github.io/vizoramax-short-izle-/';

function normalizeEmail(email) {
  return String(email ?? '').trim().toLowerCase();
}

function requirePassword(password) {
  if (typeof password !== 'string' || password.length < 8) {
    throw new Error('Şifre en az 8 karakter olmalıdır.');
  }
}

export async function signUpWithEmail({ email, password, displayName = '' }) {
  const cleanEmail = normalizeEmail(email);
  if (!cleanEmail || !cleanEmail.includes('@')) throw new Error('Geçerli bir e-posta adresi girin.');
  requirePassword(password);

  const redirectTo = APP_AUTH_REDIRECT_URL;
  const { data, error } = await supabase.auth.signUp({
    email: cleanEmail,
    password,
    options: {
      emailRedirectTo: redirectTo,
      data: displayName.trim() ? { display_name: displayName.trim() } : {},
    },
  });

  if (error) throw error;
  return {
    user: data.user,
    session: data.session,
    needsEmailConfirmation: !data.session,
  };
}

export async function signInWithEmail({ email, password }) {
  const cleanEmail = normalizeEmail(email);
  if (!cleanEmail || !password) throw new Error('E-posta ve şifre gereklidir.');

  const { data, error } = await supabase.auth.signInWithPassword({
    email: cleanEmail,
    password,
  });
  if (error) throw error;

  const verified = Boolean(data.user?.email_confirmed_at);
  if (!verified) {
    await supabase.auth.signOut();
    throw new Error('Devam etmek için önce e-posta adresinizi doğrulayın.');
  }
  return data;
}

export async function resendSignupConfirmation(email) {
  const cleanEmail = normalizeEmail(email);
  if (!cleanEmail || !cleanEmail.includes('@')) throw new Error('Geçerli bir e-posta adresi girin.');

  const { error } = await supabase.auth.resend({
    type: 'signup',
    email: cleanEmail,
    options: { emailRedirectTo: new URL('./', window.location.href).toString() },
  });
  if (error) throw error;
}

export async function sendPasswordReset(email) {
  const cleanEmail = normalizeEmail(email);
  if (!cleanEmail || !cleanEmail.includes('@')) throw new Error('Geçerli bir e-posta adresi girin.');

  const { error } = await supabase.auth.resetPasswordForEmail(cleanEmail, {
    redirectTo: new URL('./', window.location.href).toString(),
  });
  if (error) throw error;
}

export async function signOut() {
  const { error } = await supabase.auth.signOut();
  if (error) throw error;
}

export async function getVerifiedUser() {
  const { data, error } = await supabase.auth.getUser();
  if (error) throw error;
  const user = data.user;
  if (!user) return null;
  if (!user.email_confirmed_at) {
    throw new Error('Video izlemek için e-posta doğrulaması gereklidir.');
  }
  return user;
}

export async function getMembershipStatus(user) {
  if (!user?.id) return { isVip: false, plan: null, endsAt: null, lookupFailed: false };

  const { data, error } = await supabase
    .from('subscriptions')
    .select('plan,status,starts_at,ends_at,updated_at')
    .eq('user_id', user.id)
    .order('updated_at', { ascending: false })
    .limit(1)
    .maybeSingle();

  if (error) {
    // Fail closed for VIP privileges: playback may continue on the ad-supported path.
    console.error('VIP status lookup failed; using free playback.', error);
    return { isVip: false, plan: null, endsAt: null, lookupFailed: true };
  }

  if (!data) return { isVip: false, plan: null, endsAt: null, lookupFailed: false };

  const now = Date.now();
  const startsAt = data.starts_at ? Date.parse(data.starts_at) : 0;
  const endsAt = data.ends_at ? Date.parse(data.ends_at) : null;
  const status = String(data.status ?? '').toLowerCase();
  const started = Number.isFinite(startsAt) && startsAt <= now;
  const notExpired = endsAt !== null && Number.isFinite(endsAt) && endsAt > now;
  const activeWithoutEnd = status === 'active' && endsAt === null;
  const activeCancelledPeriod = ['cancelled', 'canceled'].includes(status) && notExpired;
  const isVip = started && (activeWithoutEnd || (status === 'active' && notExpired) || activeCancelledPeriod);

  return {
    isVip,
    plan: isVip ? data.plan : null,
    endsAt: data.ends_at,
    lookupFailed: false,
  };
}

export async function getWatchHistory(limit = 30) {
  const user = await getVerifiedUser();
  if (!user) return [];

  const safeLimit = Math.max(1, Math.min(100, Number(limit) || 30));
  const { data, error } = await supabase
    .from('watch_history')
    .select('episode_id,position_seconds,updated_at,episodes!inner(series_id,episode_number)')
    .eq('user_id', user.id)
    .order('updated_at', { ascending: false })
    .limit(safeLimit);

  if (error) throw error;
  return (data ?? []).map(row => ({
    episodeId: row.episode_id,
    seriesId: row.episodes?.series_id,
    episodeNumber: row.episodes?.episode_number,
    positionSeconds: row.position_seconds,
    updatedAt: row.updated_at,
  })).filter(row => row.seriesId && row.episodeNumber);
}

export async function getFavorites() {
  const user = await getVerifiedUser();
  if (!user) return [];
  const { data, error } = await supabase
    .from('favorites')
    .select('series_id,created_at')
    .eq('user_id', user.id)
    .order('created_at', { ascending: false });
  if (error) throw error;
  return data ?? [];
}

export async function setFavorite(seriesId, isFavorite) {
  if (!seriesId) throw new Error('Dizi kimliği gereklidir.');
  const user = await getVerifiedUser();
  if (!user) throw new Error('Listem için giriş yapmalısınız.');

  if (isFavorite) {
    const { error } = await supabase
      .from('favorites')
      .upsert({ user_id: user.id, series_id: seriesId }, { onConflict: 'user_id,series_id' });
    if (error) throw error;
  } else {
    const { error } = await supabase
      .from('favorites')
      .delete()
      .eq('user_id', user.id)
      .eq('series_id', seriesId);
    if (error) throw error;
  }
}

export async function saveWatchProgress({ episodeId, positionSeconds }) {
  if (!episodeId) throw new Error('Bölüm kimliği gereklidir.');
  const user = await getVerifiedUser();
  if (!user) throw new Error('İzleme geçmişi için giriş yapmalısınız.');

  const position = Math.max(0, Math.floor(Number(positionSeconds) || 0));
  const { error } = await supabase
    .from('watch_history')
    .upsert(
      { user_id: user.id, episode_id: episodeId, position_seconds: position, updated_at: new Date().toISOString() },
      { onConflict: 'user_id,episode_id' },
    );

  if (error) throw error;
}

export async function getCurrentAccountState() {
  const user = await getVerifiedUser();
  if (!user) return { user: null, isVip: false, plan: null, endsAt: null };
  const membership = await getMembershipStatus(user);
  return { user, ...membership };
}
