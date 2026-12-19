// Supabase Edge Function: episode-heartbeat
// Deploy with SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY and ALLOWED_ORIGINS secrets.
// The service-role key must never be exposed to the browser.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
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
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

Deno.serve(async (request) => {
  const origin = request.headers.get("origin") ?? "";

  if (request.method === "OPTIONS") {
    if (!origin || !allowedOrigins.includes(origin)) {
      return new Response(null, { status: 403 });
    }
    return new Response(null, {
      status: 204,
      headers: { ...corsHeaders, "Access-Control-Allow-Origin": origin },
    });
  }

  if (request.method !== "POST") return json({ error: "Method not allowed" }, 405, origin);
  if (!supabaseUrl || !serviceRoleKey || allowedOrigins.length === 0) {
    return json({ error: "Server configuration incomplete" }, 503, origin);
  }
  if (!origin || !allowedOrigins.includes(origin)) {
    return json({ error: "Origin not allowed" }, 403);
  }

  // Enforce the limit on the bytes actually read; Content-Length may be absent or misleading.
  let rawBody: string;
  try {
    rawBody = await request.text();
  } catch {
    return json({ error: "Unable to read request body" }, 400, origin);
  }
  if (new TextEncoder().encode(rawBody).byteLength > 2048) {
    return json({ error: "Payload too large" }, 413, origin);
  }

  let body: unknown;
  try {
    body = JSON.parse(rawBody);
  } catch {
    return json({ error: "Invalid JSON" }, 400, origin);
  }

  const payload = body as Record<string, unknown>;
  const episodeId = payload?.episode_id;
  const sessionId = payload?.session_id;
  const isPlaying = payload?.is_playing;
  if (!isUuid(episodeId) || !isUuid(sessionId) || typeof isPlaying !== "boolean") {
    return json({ error: "Valid episode_id, session_id and is_playing are required" }, 400, origin);
  }

  const forwarded = request.headers.get("cf-connecting-ip") ??
    request.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ??
    "unknown";
  const client = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  try {
    const ipKey = await sha256("ip:" + forwarded);
    const sessionKey = await sha256("session:" + sessionId);
    const [ipLimit, sessionLimit] = await Promise.all([
      client.rpc("consume_episode_view_rate_limit", {
        p_key_hash: ipKey,
        p_max_hits: 60,
      }),
      client.rpc("consume_episode_view_rate_limit", {
        p_key_hash: sessionKey,
        p_max_hits: 10,
      }),
    ]);

    if (ipLimit.error || sessionLimit.error) {
      return json({ error: "Rate limit check failed" }, 503, origin);
    }
    if (ipLimit.data !== true || sessionLimit.data !== true) {
      return json({ error: "Too many requests" }, 429, origin);
    }

    const { data, error } = await client.rpc("heartbeat_episode_view", {
      p_episode_id: episodeId,
      p_session_id: sessionId,
      p_is_playing: isPlaying,
    });
    if (error) return json({ error: "Unable to record playback heartbeat" }, 400, origin);
    return json({ data: Array.isArray(data) ? data[0] ?? null : data }, 200, origin);
  } catch {
    return json({ error: "Unexpected server error" }, 500, origin);
  }
});
