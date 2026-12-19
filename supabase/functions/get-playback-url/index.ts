// VizoraMax Short — short-lived signed playback URL
// Deploy as Supabase Edge Function: get-playback-url
// Required secrets: SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const allowedOrigins = (Deno.env.get("ALLOWED_ORIGINS") ?? "")
  .split(";").map((item) => item.trim()).filter(Boolean);
const originIsAllowed = (origin: string | null) =>
  !origin || (allowedOrigins.length > 0 && allowedOrigins.includes(origin));

const corsHeaders = (origin: string | null) => {
  if (!origin || !originIsAllowed(origin)) return { "Vary": "Origin" };
  return {
    "Access-Control-Allow-Origin": origin,
    "Access-Control-Allow-Headers": "authorization, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
};

Deno.serve(async (req) => {
  const origin = req.headers.get("origin");
  const cors = corsHeaders(origin);
  if (!originIsAllowed(origin)) {
    return new Response(JSON.stringify({ error: "Origin is not allowed" }), {
      status: 403,
      headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" },
    });
  }
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: cors });
  }
  const respond = (body: Record<string, unknown>, status = 200) =>
    new Response(JSON.stringify(body), {
      status,
      headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" },
    });

  if (req.method !== "POST") return respond({ error: "Method not allowed" }, 405);
  const authorization = req.headers.get("authorization") ?? "";
  const token = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
  if (!token) return respond({ error: "Authentication required" }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !anonKey || !serviceKey) {
    return respond({ error: "Playback service is not configured" }, 500);
  }

  const authClient = createClient(supabaseUrl, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
  const { data: userData, error: userError } = await authClient.auth.getUser(token);
  if (userError || !userData.user) return respond({ error: "Invalid session" }, 401);

  let payload: { episode_id?: unknown };
  try {
    payload = await req.json();
  } catch {
    return respond({ error: "Invalid JSON body" }, 400);
  }
  if (typeof payload.episode_id !== "string" ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(payload.episode_id)) {
    return respond({ error: "A valid episode_id is required" }, 400);
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: episode, error: episodeError } = await admin
    .from("episodes")
    .select("id, series_id, status, video_asset_path")
    .eq("id", payload.episode_id)
    .maybeSingle();
  if (episodeError) return respond({ error: "Could not verify episode" }, 500);
  if (!episode || episode.status !== "published" || !episode.video_asset_path) {
    return respond({ error: "Episode is not available" }, 404);
  }

  const { data: series, error: seriesError } = await admin
    .from("series")
    .select("id, producer_id, status")
    .eq("id", episode.series_id)
    .maybeSingle();
  if (seriesError) return respond({ error: "Could not verify series" }, 500);
  if (!series || series.status !== "published" || !series.producer_id) {
    return respond({ error: "Series is not available" }, 404);
  }

  const expectedPrefix = `${series.producer_id}/${series.id}/${episode.id}/`;
  if (!episode.video_asset_path.startsWith(expectedPrefix) ||
      episode.video_asset_path.includes("..") ||
      episode.video_asset_path.startsWith("/")) {
    return respond({ error: "Media path is invalid" }, 500);
  }

  const { data: signed, error: signError } = await admin.storage
    .from("vizoramax-private-videos")
    .createSignedUrl(episode.video_asset_path, 90);
  if (signError || !signed?.signedUrl) {
    return respond({ error: "Playback URL could not be created" }, 500);
  }

  return respond({
    playback_url: signed.signedUrl,
    expires_in: 90,
    episode_id: episode.id,
  });
});
