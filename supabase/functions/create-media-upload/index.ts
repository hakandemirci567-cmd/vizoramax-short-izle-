import { withSupabase } from "npm:@supabase/server@1.10.0";

const allowedOrigins = new Set([
  "https://hakandemirci567-cmd.github.io",
  "https://www.vizoramaxshortizle.com",
  "http://localhost:5173",
  "http://localhost:3000",
]);

function cors(req: Request): HeadersInit {
  const origin = req.headers.get("origin") ?? "";
  return {
    ...(origin && allowedOrigins.has(origin) ? { "Access-Control-Allow-Origin": origin } : {}),
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
}

function reply(req: Request, body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors(req), "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

Deno.serve(withSupabase({ auth: "user" }, async (req, ctx) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors(req) });
  if (req.headers.get("origin") && !allowedOrigins.has(req.headers.get("origin")!)) {
    return reply(req, { error: "Origin not allowed" }, 403);
  }
  if (req.method !== "POST") return reply(req, { error: "Method not allowed" }, 405);

  try {
    const { data: { user }, error: userError } = await ctx.supabase.auth.getUser();
    if (userError || !user || !user.email_confirmed_at) {
      return reply(req, { error: "Verified account required" }, 403);
    }

    let body: Record<string, unknown>;
    try { body = await req.json(); } catch { return reply(req, { error: "Invalid JSON body" }, 400); }

    const mediaKind = body.media_kind;
    const seriesId = typeof body.series_id === "string" ? body.series_id : "";
    const episodeId = typeof body.episode_id === "string" ? body.episode_id : null;
    const fileName = typeof body.file_name === "string" ? body.file_name.trim() : "";
    const contentType = typeof body.content_type === "string" ? body.content_type.toLowerCase() : "";
    const declaredSize = Number(body.file_size_bytes);

    const uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
    if (!uuidPattern.test(seriesId) || !fileName || fileName.length > 180 ||
        !/^[A-Za-z0-9][A-Za-z0-9._-]*$/.test(fileName) || fileName.includes("..") ||
        !Number.isSafeInteger(declaredSize) || declaredSize <= 0) {
      return reply(req, { error: "Invalid upload details" }, 400);
    }

    const extension = fileName.split(".").pop()?.toLowerCase() ?? "";
    const videoTypes: Record<string, string> = {
      mp4: "video/mp4", mov: "video/quicktime", webm: "video/webm",
    };
    const coverTypes: Record<string, string> = {
      jpg: "image/jpeg", jpeg: "image/jpeg", png: "image/png", webp: "image/webp",
    };

    let bucketId: string;
    const maxBytes = mediaKind === "video" ? 512 * 1024 * 1024 : 10 * 1024 * 1024;
    if (mediaKind === "video") {
      if (!episodeId || !uuidPattern.test(episodeId) || videoTypes[extension] !== contentType) {
        return reply(req, { error: "Video type or episode is invalid" }, 400);
      }
      bucketId = "series-source";
    } else if (mediaKind === "cover") {
      if (episodeId || coverTypes[extension] !== contentType) {
        return reply(req, { error: "Artwork type is invalid" }, 400);
      }
      bucketId = "series-artwork";
    } else {
      return reply(req, { error: "Unsupported media kind" }, 400);
    }

    if (declaredSize > maxBytes) return reply(req, { error: "File exceeds the allowed size" }, 413);

    const admin = ctx.supabaseAdmin;
    const { data: producer, error: producerError } = await admin
      .from("producer_profiles")
      .select("id")
      .eq("user_id", user.id)
      .eq("account_status", "active")
      .maybeSingle();

    if (producerError) throw producerError;
    if (!producer) return reply(req, { error: "Active creator account required" }, 403);

    const { data: series, error: seriesError } = await admin
      .from("series")
      .select("id, producer_id, status")
      .eq("id", seriesId)
      .eq("producer_id", producer.id)
      .maybeSingle();

    if (seriesError) throw seriesError;
    if (!series || !["draft", "published"].includes(series.status)) {
      return reply(req, { error: "Series not available for upload" }, 404);
    }
    if (mediaKind === "cover" && series.status !== "draft") {
      return reply(req, { error: "Artwork changes to published series require review" }, 409);
    }

    if (mediaKind === "video") {
      const { data: episode, error: episodeError } = await admin
        .from("episodes")
        .select("id")
        .eq("id", episodeId)
        .eq("series_id", seriesId)
        .eq("status", "draft")
        .maybeSingle();

      if (episodeError) throw episodeError;
      if (!episode) return reply(req, { error: "Draft episode not found" }, 404);
    }

    const hourAgo = new Date(Date.now() - 60 * 60 * 1000).toISOString();
    const dayAgo = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
    const { count: hourCount, error: hourError } = await admin
      .from("media_upload_requests")
      .select("id", { count: "exact", head: true })
      .eq("user_id", user.id)
      .gte("created_at", hourAgo);

    if (hourError) throw hourError;
    if ((hourCount ?? 0) >= 5) return reply(req, { error: "Hourly upload limit reached" }, 429);

    const { data: dailyRows, error: dailyError } = await admin
      .from("media_upload_requests")
      .select("declared_size_bytes")
      .eq("user_id", user.id)
      .gte("created_at", dayAgo);

    if (dailyError) throw dailyError;
    const dailyBytes = (dailyRows ?? []).reduce(
      (sum: number, row: { declared_size_bytes: number | string }) => sum + Number(row.declared_size_bytes),
      0,
    );
    if ((dailyRows?.length ?? 0) >= 20 || dailyBytes + declaredSize > 1024 * 1024 * 1024) {
      return reply(req, { error: "Daily upload limit reached" }, 429);
    }

    const objectPath = mediaKind === "video"
      ? `${producer.id}/${series.id}/${episodeId}/${crypto.randomUUID()}.${extension}`
      : `${producer.id}/${series.id}/artwork/${crypto.randomUUID()}.${extension}`;

    const { data: signed, error: signedError } = await admin.storage
      .from(bucketId)
      .createSignedUploadUrl(objectPath, { upsert: false });

    if (signedError || !signed?.token) {
      console.error("Signed upload ticket creation failed");
      return reply(req, { error: "Could not create upload ticket" }, 502);
    }

    const expiresAt = new Date(Date.now() + 2 * 60 * 60 * 1000).toISOString();
    const { data: uploadRecord, error: insertError } = await admin
      .from("media_upload_requests")
      .insert({
        user_id: user.id,
        producer_id: producer.id,
        series_id: series.id,
        episode_id: episodeId,
        media_kind: mediaKind,
        bucket_id: bucketId,
        object_path: objectPath,
        content_type: contentType,
        declared_size_bytes: declaredSize,
        expires_at: expiresAt,
      })
      .select("id")
      .single();

    if (insertError || !uploadRecord) {
      console.error("Upload ledger insert failed");
      return reply(req, { error: "Could not register upload request" }, 500);
    }

    const projectRef = new URL(Deno.env.get("SUPABASE_URL")!).hostname.split(".")[0];
    return reply(req, {
      upload_id: uploadRecord.id,
      bucket: bucketId,
      path: objectPath,
      token: signed.token,
      upload_method: mediaKind === "video" ? "tus" : "uploadToSignedUrl",
      upload_endpoint: mediaKind === "video"
        ? `https://${projectRef}.storage.supabase.co/storage/v1/upload/resumable`
        : null,
      expires_in: 7200,
    }, 201);
  } catch (error) {
    console.error("create-media-upload failed", error instanceof Error ? error.message : "unknown");
    return reply(req, { error: "Upload request failed" }, 500);
  }
}));
