import { withSupabase } from "npm:@supabase/server@1.10.0";

const allowedOrigins = new Set([
  "https://hakandemirci567-cmd.github.io",
  "https://www.vizoramaxshortizle.com",
  "http://localhost:5173",
  "http://localhost:3000",
]);
const uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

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
    headers: {
      ...cors(req),
      "Content-Type": "application/json",
      "Cache-Control": "private, no-store",
      "X-Content-Type-Options": "nosniff",
    },
  });
}

Deno.serve(withSupabase({ auth: "none" }, async (req, ctx) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors(req) });
  const origin = req.headers.get("origin") ?? "";
  if (origin && !allowedOrigins.has(origin)) {
    return reply(req, { error: "Origin not allowed" }, 403);
  }
  if (req.method !== "POST") return reply(req, { error: "Method not allowed" }, 405);

  try {
    let body: Record<string, unknown>;
    try {
      body = await req.json();
    } catch {
      return reply(req, { error: "Invalid JSON body" }, 400);
    }

    const rawIds = body.series_ids;
    if (!Array.isArray(rawIds) || rawIds.length < 1 || rawIds.length > 20 ||
        rawIds.some((id) => typeof id !== "string" || !uuidPattern.test(id))) {
      return reply(req, { error: "Provide 1 to 20 valid series IDs" }, 400);
    }
    const seriesIds = [...new Set(rawIds as string[])];
    const admin = ctx.supabaseAdmin;

    // This endpoint is intentionally public for published catalogue artwork only.
    // It never accepts a storage path and never signs draft or unverified uploads.
    const { data: rows, error: seriesError } = await admin
      .from("series")
      .select("id, producer_id, poster_path")
      .in("id", seriesIds)
      .eq("status", "published")
      .not("poster_path", "is", null);

    if (seriesError) throw seriesError;
    if (!rows?.length) return reply(req, { posters: [] });

    const eligible = rows.filter((row) => {
      if (!row.producer_id || !row.poster_path) return false;
      const prefix = `${row.producer_id}/${row.id}/artwork/`;
      return row.poster_path.startsWith(prefix) &&
        !row.poster_path.includes("..") &&
        !row.poster_path.startsWith("/");
    });
    if (!eligible.length) return reply(req, { posters: [] });

    const { data: uploads, error: uploadError } = await admin
      .from("media_upload_requests")
      .select("series_id, producer_id, object_path, actual_size_bytes")
      .in("series_id", eligible.map((row) => row.id))
      .eq("bucket_id", "series-artwork")
      .eq("media_kind", "cover")
      .eq("status", "completed");

    if (uploadError) throw uploadError;
    const verifiedPaths = new Set((uploads ?? [])
      .filter((upload) => Number(upload.actual_size_bytes) > 0)
      .map((upload) => `${upload.series_id}:${upload.producer_id}:${upload.object_path}`));

    const posters = (await Promise.all(eligible.map(async (row) => {
      const key = `${row.id}:${row.producer_id}:${row.poster_path}`;
      if (!verifiedPaths.has(key)) return null;
      const { data: signed, error: signedError } = await admin.storage
        .from("series-artwork")
        .createSignedUrl(row.poster_path, 900);
      if (signedError || !signed?.signedUrl) {
        console.error("Could not sign a published artwork object");
        return null;
      }
      return { series_id: row.id, poster_url: signed.signedUrl, expires_in: 900 };
    }))).filter(Boolean);

    return reply(req, { posters });
  } catch (error) {
    console.error("get-public-series-artwork-urls failed", error instanceof Error ? error.message : "unknown");
    return reply(req, { error: "Could not load published artwork" }, 500);
  }
}));
