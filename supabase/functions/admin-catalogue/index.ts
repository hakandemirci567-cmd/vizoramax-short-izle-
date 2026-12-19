// Supabase Edge Function: admin-catalogue
// Secure catalogue publishing. Requires a signed-in user with app_metadata.role = "admin".
// Required secrets: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, ALLOWED_ORIGINS.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";\nconst videoBucket = Deno.env.get("VIDEO_BUCKET") ?? "";
const allowedOrigins = (Deno.env.get("ALLOWED_ORIGINS") ?? "")
  .split(",").map((value) => value.trim()).filter(Boolean);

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
function cleanText(value: unknown, max: number, required = false): string | null {
  if (typeof value !== "string") return required ? null : "";
  const result = value.trim();
  if ((required && !result) || result.length > max) return null;
  return result;
}
function fail(message: string, status: number, origin: string) {
  return json({ error: message }, status, origin);
}

Deno.serve(async (request) => {
  const origin = request.headers.get("origin") ?? "";
  if (request.method === "OPTIONS") {
    if (!origin || !allowedOrigins.includes(origin)) return new Response(null, { status: 403 });
    return new Response(null, { status: 204, headers: { ...corsHeaders, "Access-Control-Allow-Origin": origin } });
  }
  if (request.method !== "POST") return fail("Method not allowed", 405, origin);
  if (!origin || !allowedOrigins.includes(origin)) return fail("Origin not allowed", 403, origin);
  if (!supabaseUrl || !serviceRoleKey) return fail("Admin service is not configured", 503, origin);

  const authorization = request.headers.get("authorization") ?? "";
  const bearer = authorization.match(/^Bearer\s+(.+)$/i);
  if (!bearer) return fail("Sign-in required", 401, origin);

  let rawBody = "";
  try { rawBody = await request.text(); } catch { return fail("Unable to read request", 400, origin); }
  if (new TextEncoder().encode(rawBody).byteLength > 12000) return fail("Payload too large", 413, origin);

  let payload: Record<string, unknown>;
  try { payload = JSON.parse(rawBody) as Record<string, unknown>; }
  catch { return fail("Invalid JSON", 400, origin); }

  const client = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  try {
    const { data: authData, error: authError } = await client.auth.getUser(bearer[1]);
    const user = authData?.user;
    if (authError || !user) return fail("Invalid session", 401, origin);
    if (user.app_metadata?.role !== "admin") return fail("Administrator access required", 403, origin);

    const action = payload.action;
    let entityType = "";
    let entityId = "";
    let resultData: Record<string, unknown> | null = null;

    if (action === "list_catalogue") {
      const { data: seriesRows, error: seriesError } = await client
        .from("series")
        .select("id,title,slug,synopsis,category,cover_path,producer_id,producer_profiles(studio_name),content_type,original_language,status,published_at,episodes(id,episode_number,title,synopsis,duration_seconds,video_asset_path,access_tier,status,published_at)")
        .order("created_at", { ascending: false })
        .limit(200);
      if (seriesError) return fail("Catalogue could not be loaded", 400, origin);
      return json({ ok: true, data: seriesRows ?? [] }, 200, origin);
    } else if (action === "list_producers") {
      const { data: producerRows, error: producerError } = await client
        .from("producer_profiles")
        .select("id,user_id,studio_name,contact_email,account_status,created_at,series(id,title,status),producer_ledger(amount,currency,entry_status,entry_type)")
        .order("created_at", { ascending: false })
        .limit(300);
      if (producerError) return fail("Producer accounts could not be loaded", 400, origin);
      return json({ ok: true, data: producerRows ?? [] }, 200, origin);
    } else if (action === "save_producer") {
      const ownerUserId = payload.user_id;
      const studioName = cleanText(payload.studio_name, 120, true);
      const contactEmail = cleanText(payload.contact_email, 254);
      const accountStatus = cleanText(payload.account_status ?? "pending", 20, true);
      if (!isUuid(ownerUserId) || !studioName ||
          !["pending", "active", "suspended"].includes(accountStatus ?? "") ||
          (contactEmail && !/^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$/.test(contactEmail))) {
        return fail("Producer account fields are invalid", 400, origin);
      }
      const { data: ownerResult, error: ownerError } = await client.auth.admin.getUserById(ownerUserId);
      if (ownerError || !ownerResult?.user) return fail("A registered member account is required before producer approval", 404, origin);
      const values = {
        user_id: ownerUserId,
        studio_name: studioName,
        contact_email: contactEmail || ownerResult.user.email || null,
        account_status: accountStatus,
      };
      const { data, error } = await client.from("producer_profiles")
        .upsert(values, { onConflict: "user_id" })
        .select("id,user_id,studio_name,contact_email,account_status,created_at")
        .single();
      if (error || !data) return fail("Producer account could not be saved", 400, origin);
      resultData = data as Record<string, unknown>;
      entityType = "producer";
      entityId = String(data.id);
    } else if (action === "save_series") {
      const title = cleanText(payload.title, 90, true);
      const slug = cleanText(payload.slug, 110, true);
      const synopsis = cleanText(payload.synopsis, 3000);
      const category = cleanText(payload.category, 30, true);
      const coverPath = cleanText(payload.cover_path, 1000);
      const contentType = cleanText(payload.content_type ?? "partner", 20, true);
      const language = cleanText(payload.original_language ?? "tr", 12, true);
      const status = cleanText(payload.status ?? "draft", 20, true);
      const producerId = payload.producer_id == null || payload.producer_id === "" ? null : payload.producer_id;
      if (!title || !slug || !category || !["Aksiyon", "Romantik", "Fantastik", "Dram", "Tarihî", "Gizem", "İntikam"].includes(category) ||
          !["partner", "original", "co_production"].includes(contentType ?? "") ||
          !["draft", "review", "published", "archived"].includes(status ?? "") || !language ||
          (producerId !== null && !isUuid(producerId))) {
        return fail("Series fields are invalid", 400, origin);
      }
      if (producerId) {
        const { data: producer } = await client.from("producer_profiles").select("id,account_status").eq("id", producerId).maybeSingle();
        if (!producer || producer.account_status !== "active") return fail("Select an active producer account for this series", 409, origin);
      }
      const values = {
        title, slug, synopsis: synopsis ?? "", category, cover_path: coverPath || null,
        producer_id: producerId, content_type: contentType, original_language: language, status,
        published_at: status === "published" ? new Date().toISOString() : null,
      };
      const id = payload.id;
      if (id !== undefined && !isUuid(id)) return fail("Series ID is invalid", 400, origin);
      const query = isUuid(id)
        ? client.from("series").update(values).eq("id", id)
        : client.from("series").insert(values);
      const { data, error } = await query.select("id,title,slug,status").single();
      if (error || !data) return fail("Series could not be saved", 400, origin);
      resultData = data as Record<string, unknown>;
      entityType = "series";
      entityId = String(data.id);
    } else if (action === "save_episode") {
      const seriesId = payload.series_id;
      const title = cleanText(payload.title, 120, true);
      const synopsis = cleanText(payload.synopsis, 3000);
      const episodeNumber = Number(payload.episode_number);
      const duration = payload.duration_seconds == null || payload.duration_seconds === ""
        ? null : Number(payload.duration_seconds);
      const videoPath = cleanText(payload.video_asset_path, 1000);
      const accessTier = cleanText(payload.access_tier ?? "free", 10, true);
      const status = cleanText(payload.status ?? "draft", 20, true);
      if (!isUuid(seriesId) || !title || !Number.isInteger(episodeNumber) || episodeNumber < 1 ||
          (duration !== null && (!Number.isInteger(duration) || duration < 1 || duration > 3600)) ||
          !["free", "vip"].includes(accessTier ?? "") ||
          !["draft", "review", "published", "archived"].includes(status ?? "") ||
          (videoPath && (videoPath.startsWith("/") || videoPath.includes("\\") ||
            videoPath.split("/").some((part) => part === "." || part === "..") ||
            /[?#]/.test(videoPath) || /^https?:\/\//i.test(videoPath)))) {
        return fail("Episode fields are invalid", 400, origin);
      }
      if (status === "published") {
        const { data: parent } = await client.from("series").select("status").eq("id", seriesId).maybeSingle();
        if (!parent || parent.status !== "published") return fail("Publish the series before publishing its episodes", 409, origin);
        if (!videoPath) return fail("A private Storage object path is required before publishing", 400, origin);
        if (!videoBucket) return fail("Private video Storage is not configured", 503, origin);
        if (!videoPath.startsWith(`series/${seriesId}/`)) {
          return fail("Episode video must belong to the selected series", 400, origin);
        }
        const pathParts = videoPath.split("/");
        const fileName = pathParts.pop() ?? "";
        const folder = pathParts.join("/");
        const { data: storedFiles, error: storageError } = await client.storage
          .from(videoBucket).list(folder, { search: fileName, limit: 20 });
        if (storageError || !storedFiles?.some((file) => file.name === fileName)) {
          return fail("The video object was not found in private Storage. Complete the upload before publishing.", 409, origin);
        }
      }
      const values = {
        series_id: seriesId, title, synopsis: synopsis ?? "", episode_number: episodeNumber,
        duration_seconds: duration, video_asset_path: videoPath || null,
        access_tier: accessTier, status,
        published_at: status === "published" ? new Date().toISOString() : null,
      };
      const id = payload.id;
      if (id !== undefined && !isUuid(id)) return fail("Episode ID is invalid", 400, origin);
      const query = isUuid(id)
        ? client.from("episodes").update(values).eq("id", id)
        : client.from("episodes").insert(values);
      const { data, error } = await query.select("id,series_id,episode_number,title,status,access_tier").single();
      if (error || !data) return fail("Episode could not be saved", 400, origin);
      resultData = data as Record<string, unknown>;
      entityType = "episode";
      entityId = String(data.id);
    } else {
      return fail("Unsupported admin action", 400, origin);
    }

    await client.from("audit_logs").insert({
      actor_user_id: user.id,
      action: String(action),
      entity_type: entityType,
      entity_id: entityId,
      details: { result: resultData },
    });

    return json({ ok: true, data: resultData }, 200, origin);
  } catch {
    return fail("Unexpected admin catalogue error", 500, origin);
  }
});
