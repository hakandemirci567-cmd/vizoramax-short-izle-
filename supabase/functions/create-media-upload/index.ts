// VizoraMax Short — create a scoped private-media upload ticket
// Deploy as Supabase Edge Function: create-media-upload
// The client uploads with storage.from(bucket).uploadToSignedUrl(path, token, file).
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const allowedOrigins = (Deno.env.get("ALLOWED_ORIGINS") ?? "")
  .split(";").map((item) => item.trim()).filter(Boolean);
const originIsAllowed = (origin: string | null) =>
  !origin || (allowedOrigins.length > 0 && allowedOrigins.includes(origin));
const corsHeaders = (origin: string | null) => !origin || !originIsAllowed(origin)
  ? { "Vary": "Origin" }
  : {
      "Access-Control-Allow-Origin": origin,
      "Access-Control-Allow-Headers": "authorization, apikey, content-type",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Vary": "Origin",
    };

Deno.serve(async (req) => {
  const origin = req.headers.get("origin");
  const cors = corsHeaders(origin);
  const respond = (body: Record<string, unknown>, status = 200) =>
    new Response(JSON.stringify(body), {
      status,
      headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" },
    });

  if (!originIsAllowed(origin)) return respond({ error: "Origin is not allowed" }, 403);
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return respond({ error: "Method not allowed" }, 405);

  const authorization = req.headers.get("authorization") ?? "";
  const token = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
  if (!token) return respond({ error: "Authentication required" }, 401);

  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anon || !service) return respond({ error: "Upload service is not configured" }, 500);

  const userClient = createClient(url, anon, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
  const { data: authData, error: authError } = await userClient.auth.getUser(token);
  if (authError || !authData.user) return respond({ error: "Invalid session" }, 401);

  let body: { media_kind?: unknown; series_id?: unknown; episode_id?: unknown; file_name?: unknown; content_type?: unknown };
  try { body = await req.json(); } catch { return respond({ error: "Invalid JSON body" }, 400); }

  const kind = body.media_kind;
  if (kind !== "video" && kind !== "cover") return respond({ error: "media_kind must be video or cover" }, 400);
  if (typeof body.series_id !== "string" ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(body.series_id)) {
    return respond({ error: "A valid series_id is required" }, 400);
  }
  if (typeof body.file_name !== "string" || body.file_name.length > 180 ||
      !/^[A-Za-z0-9][A-Za-z0-9._-]*$/.test(body.file_name) || body.file_name.includes("..")) {
    return respond({ error: "Invalid file_name" }, 400);
  }

  const videoTypes: Record<string, string> = {
    mp4: "video/mp4", webm: "video/webm", mov: "video/quicktime",
  };
  const coverTypes: Record<string, string> = {
    jpg: "image/jpeg", jpeg: "image/jpeg", png: "image/png", webp: "image/webp",
  };
  const extension = body.file_name.split(".").pop()?.toLowerCase() ?? "";
  const allowedType = (kind === "video" ? videoTypes : coverTypes)[extension];
  if (!allowedType || body.content_type !== allowedType) {
    return respond({ error: "File extension and content_type do not match an allowed format" }, 415);
  }

  const admin = createClient(url, service, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: producer, error: producerError } = await admin
    .from("producer_profiles")
    .select("id")
    .eq("user_id", authData.user.id)
    .eq("account_status", "active")
    .maybeSingle();
  if (producerError) return respond({ error: "Could not verify producer account" }, 500);
  if (!producer) return respond({ error: "Active producer account required" }, 403);

  let path: string;
  let bucket: string;
  if (kind === "video") {
    if (typeof body.episode_id !== "string" ||
        !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(body.episode_id)) {
      return respond({ error: "A valid episode_id is required for video" }, 400);
    }
    const { data: episode, error } = await admin
      .from("episodes")
      .select("id, series_id, status")
      .eq("id", body.episode_id)
      .eq("series_id", body.series_id)
      .maybeSingle();
    if (error) return respond({ error: "Could not verify episode" }, 500);
    if (!episode || episode.status !== "draft") return respond({ error: "Draft episode not found" }, 404);
    const { data: series, error: seriesError } = await admin
      .from("series")
      .select("id, status, producer_id")
      .eq("id", body.series_id)
      .maybeSingle();
    if (seriesError) return respond({ error: "Could not verify series" }, 500);
    if (!series || series.producer_id !== producer.id || !["draft", "published"].includes(series.status)) {
      return respond({ error: "Series is not eligible for upload" }, 403);
    }
    bucket = "vizoramax-private-videos";
    path = `${producer.id}/${series.id}/${episode.id}/${crypto.randomUUID()}.${extension}`;
  } else {
    const { data: series, error } = await admin
      .from("series")
      .select("id, status, producer_id")
      .eq("id", body.series_id)
      .maybeSingle();
    if (error) return respond({ error: "Could not verify series" }, 500);
    if (!series || series.producer_id !== producer.id || series.status !== "draft") {
      return respond({ error: "Owned draft series required for cover upload" }, 403);
    }
    bucket = "vizoramax-private-covers";
    path = `${producer.id}/${series.id}/${crypto.randomUUID()}.${extension}`;
  }

  const { data: ticket, error: ticketError } = await admin.storage
    .from(bucket)
    .createSignedUploadUrl(path, { upsert: false });
  if (ticketError || !ticket?.token) return respond({ error: "Could not create upload ticket" }, 500);

  return respond({
    bucket,
    path,
    token: ticket.token,
    upload_method: "uploadToSignedUrl",
    expires_in: 7200,
  });
});
