// Supabase Edge Function: admin-media-upload-url
// Issues a short-lived, single-object upload token only to trusted administrators.
// Required secrets: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, ALLOWED_ORIGINS,
// VIDEO_BUCKET (private), POSTER_BUCKET (public-read poster bucket).

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const url = Deno.env.get("SUPABASE_URL") ?? "";
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const allowedOrigins = (Deno.env.get("ALLOWED_ORIGINS") ?? "")
  .split(",").map((value) => value.trim()).filter(Boolean);
const videoBucket = Deno.env.get("VIDEO_BUCKET") ?? "";
const posterBucket = Deno.env.get("POSTER_BUCKET") ?? "";\nconst videoMaxBytes = Number(Deno.env.get("VIDEO_MAX_BYTES") ?? "2147483648");\nconst posterMaxBytes = Number(Deno.env.get("POSTER_MAX_BYTES") ?? "10485760");

const cors = {
  "Access-Control-Allow-Headers": "authorization, apikey, x-client-info, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

function reply(data: unknown, status: number, origin: string) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      ...cors,
      ...(origin && allowedOrigins.includes(origin) ? { "Access-Control-Allow-Origin": origin } : {}),
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
    },
  });
}

function fail(message: string, status: number, origin: string) {
  return reply({ error: message }, status, origin);
}

function uuid(value: unknown): value is string {
  return typeof value === "string" &&
    /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value);
}

Deno.serve(async (request) => {
  const origin = request.headers.get("origin") ?? "";
  if (request.method === "OPTIONS") {
    if (!origin || !allowedOrigins.includes(origin)) return new Response(null, { status: 403 });
    return new Response(null, { status: 204, headers: { ...cors, "Access-Control-Allow-Origin": origin } });
  }
  if (request.method !== "POST") return fail("Method not allowed", 405, origin);
  if (!origin || !allowedOrigins.includes(origin)) return fail("Origin not allowed", 403, origin);
  if (!url || !serviceKey) return fail("Media upload service is not configured", 503, origin);

  const auth = request.headers.get("authorization") ?? "";
  const bearer = auth.match(/^Bearer\\s+(.+)$/i);
  if (!bearer) return fail("Administrator sign-in required", 401, origin);

  let body: Record<string, unknown>;
  try {
    const raw = await request.text();
    if (new TextEncoder().encode(raw).byteLength > 3000) return fail("Payload too large", 413, origin);
    body = JSON.parse(raw) as Record<string, unknown>;
  } catch {
    return fail("Invalid JSON", 400, origin);
  }

  const kind = body.asset_type;
  const seriesId = body.series_id;
  if (!uuid(seriesId)) return fail("A valid series ID is required", 400, origin);

  const fileSize = Number(body.file_size);
  if (!Number.isSafeInteger(fileSize) || fileSize <= 0) return fail("A valid file size is required", 400, origin);
  let bucket = "";
  let extension = "";
  let contentType = "";
  let prefix = "";
  if (kind === "episode_video") {
    if (!videoBucket) return fail("Private video bucket is not configured", 503, origin);
    const allowed: Record<string, string> = {
      "video/mp4": "mp4",
      "video/webm": "webm",
    };
    contentType = typeof body.content_type === "string" ? body.content_type.toLowerCase() : "";
    extension = allowed[contentType] ?? "";
    if (!extension) return fail("Only MP4 and WebM video files are accepted", 415, origin);
    bucket = videoBucket;
    prefix = "series";
  } else if (kind === "series_poster") {
    if (!posterBucket) return fail("Poster bucket is not configured", 503, origin);
    const allowed: Record<string, string> = {
      "image/jpeg": "jpg",
      "image/png": "png",
      "image/webp": "webp",
    };
    contentType = typeof body.content_type === "string" ? body.content_type.toLowerCase() : "";
    extension = allowed[contentType] ?? "";
    if (!extension) return fail("Only JPEG, PNG and WebP poster images are accepted", 415, origin);
    bucket = posterBucket;
    prefix = "series";
  } else {
    return fail("Unsupported media type", 400, origin);
  }

  const objectPath = `${prefix}/${seriesId}/${crypto.randomUUID()}.${extension}`;
  const client = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  try {
    const { data: authData, error: authError } = await client.auth.getUser(bearer[1]);
    const user = authData?.user;
    if (authError || !user) return fail("Invalid administrator session", 401, origin);
    if (user.app_metadata?.role !== "admin") return fail("Administrator access required", 403, origin);

    const { data, error } = await client.storage.from(bucket).createSignedUploadUrl(objectPath);
    if (error || !data?.token) return fail("Could not create a secure upload token. Check that the Storage bucket exists.", 400, origin);

    return reply({
      ok: true,
      bucket,
      path: objectPath,
      token: data.token,
      content_type: contentType,
      upload_mode: kind === "episode_video" ? "tus-resumable" : "signed-single-upload",
    }, 200, origin);
  } catch {
    return fail("Unexpected media upload error", 500, origin);
  }
});
