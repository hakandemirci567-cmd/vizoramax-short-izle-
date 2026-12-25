import { createClient } from 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.121.0/+esm';

export const SUPABASE_URL = 'https://tkvbjyhhgfkycsmhtalp.supabase.co';
export const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_cenfVeGrUMqMcO43-88IVA_2jQNxepF';

export const supabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
  auth: {
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: true,
  },
});

// Public catalogue requests use a separate anonymous session so catalogue
// browsing remains public even if a visitor has an unverified auth session.
export const publicSupabase = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
  auth: {
    persistSession: false,
    autoRefreshToken: false,
    detectSessionInUrl: false,
    storageKey: 'vizoramax-public-catalogue',
  },
});
