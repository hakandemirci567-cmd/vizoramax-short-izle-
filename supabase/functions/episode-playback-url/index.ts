// Supabase Edge Function: episode-playback-url
// Returns short-lived signed URLs for private episode objects.
// Required secrets: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, ALLOWED_ORIGINS, VIDEO_BUCKET.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const videoBucket = Deno.env.get("VIDEO_BUCKET") ?? "";
const allowedOrigins = (Deno.env.get("ALLOWED_ORIGINS") ?? "")
  .split(",")
  .map((value) => value.trim())
  .filter(Boolean);

const corsHeaders = {
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

function json(data: unknown, status = 200, origin = "") {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...corsHeaders,
      ...(origin && allowedOrigins.includes(origin) ? { "Access-Control-Allow-Origin": origin } : {}),
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
    },
  });
}

function isUuid(value: unknown): value is string {
  return typeof value === "string" &&
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

async function sha256(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(digest)).map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

Deno.serve(async (request) => {
  const origin = request.headers.get("origin") ?? "";

  if (request.method === "OPTIONS") {
    if (!origin || !allowedOrigins.includes(origin)) return new Response(null, { status: 403 });
    return new Response(null, { status: 204, headers: { ...corsHeaders, "Access-Control-Allow-Origin": origin } });
  }

  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405, origin);
  if (!origin || !allowedOrigins.includes(origin)) return json({ error: "Origin not allowed" }, 403);
  if (!supabaseUrl || !serviceRoleKey || !videoBucket) {
    return json({ error: "Playback URL service is not configured" }, 503, origin);
  }

  let rawBody: string;
  try {
    rawBody = await request.text();
  } catch {
    return json({ error: "Unable to read request body" }, 400, origin);
  }
  if (new TextEncoder().encode(rawBody).byteLength > 2048) {
    return json({ error: "Payload too large" }, 413, origin);
  }

  let payload: Record<string, unknown>;
  try {
    payload = JSON.parse(rawBody) as Record<string, unknown>;
  } catch {
    return json({ error: "Invalid JSON" }, 400, origin);
  }

  const episodeId = payload?.episode_id;
  if (!isUuid(episodeId)) return json({ error: "Valid episode_id is required" }, 400, origin);

  const client = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  try {
    const ip = request.headers.get("cf-connecting-ip") ??
      request.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ??
      "unknown";
    const keyHash = await sha256("playback-url-ip:" + ip);
    const limit = await client.rpc("consume_episode_view_rate_limit", {
      p_key_hash: keyHash,
      p_max_hits: 30,
    });
    if (limit.error) return json({ error: "Rate limit check failed" }, 503, origin);
    if (limit.data !== true) return json({ error: "Too many requests" }, 429, origin);

    const { data: episode, error: episodeError } = await client
      .from("episodes")
      .select("video_asset_path, status, series_id, access_tier")
      .eq("id", episodeId)
      .maybeSingle();

    if (episodeError || !episode || episode.status !== "published") {
      return json({ error: "Published episode not found" }, 404, origin);
    }

    const { data: series, error: seriesError } = await client
      .from("series")
      .select("status")
      .eq("id", episode.series_id)
      .maybeSingle();

    if (seriesError || !series || series.status !== "published") {
      return json({ error: "Published series not found" }, 404, origin);
    }

    // VIP entitlement is checked server-side. Never trust a browser-supplied VIP flag.
    if (episode.access_tier === "vip") {
      const authorization = request.headers.get("authorization") ?? "";
      const bearer = authorization.match(/^Bearer\\s+(.+)$/i);
      if (!bearer) return json({ error: "VIP membership required" }, 401, origin);

      const { data: authData, error: authError } = await client.auth.getUser(bearer[1]);
      const userId = authData?.user?.id;
      if (authError || !userId) return json({ error: "Valid sign-in required" }, 401, origin);

      const { data: membership, error: membershipError } = await client
        .from("vip_memberships")
        .select("id")
        .eq("user_id", userId)
        .eq("membership_status", "active")
        .gt("current_period_end", new Date().toISOString())
        .limit(1)
        .maybeSingle();

      if (membershipError) return json({ error: "Membership verification unavailable" }, 503, origin);
      if (!membership) return json({ error: "Active VIP membership required" }, 403, origin);
    } else if (episode.access_tier !== "free") {
      return json({ error: "Episode access tier is invalid" }, 403, origin);
    }

    const objectPath = episode.video_asset_path;
    if (typeof objectPath !== "string" || !objectPath.trim() ||
        objectPath.startsWith("/") || objectPath.includes("\\") ||
        objectPath.split("/").some((part) => part === "." || part === "..") ||
        /[?#]/.test(objectPath) || /^https?:\/\//i.test(objectPath)) {
      return json({ error: "Episode media path is invalid" }, 400, origin);
    }

    const { data: signed, error: signedError } = await client.storage
      .from(videoBucket)
      .createSignedUrl(objectPath, 300);

    if (signedError || !signed?.signedUrl) {
      return json({ error: "Unable to authorize episode media" }, 503, origin);
    }

    return json({ url: signed.signedUrl, expires_in: 300 }, 200, origin);
  } catch {
    return json({ error: "Unexpected playback URL error" }, 500, origin);
  }
});
