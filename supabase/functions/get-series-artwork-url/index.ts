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

    const body = await req.json();
    const seriesId = typeof body?.series_id === "string" ? body.series_id : "";
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(seriesId)) {
      return reply(req, { error: "A valid series_id is required" }, 400);
    }

    const admin = ctx.supabaseAdmin;
    const { data: series, error: seriesError } = await admin
      .from("series")
      .select("id, producer_id, status, poster_path")
      .eq("id", seriesId)
      .maybeSingle();

    if (seriesError) throw seriesError;
    if (!series?.poster_path || !series.producer_id) {
      return reply(req, { error: "Artwork not found" }, 404);
    }

    if (series.status !== "published") {
      const { data: owner, error: ownerError } = await admin
        .from("producer_profiles")
        .select("id")
        .eq("id", series.producer_id)
        .eq("user_id", user.id)
        .eq("account_status", "active")
        .maybeSingle();

      if (ownerError) throw ownerError;
      if (!owner) return reply(req, { error: "Artwork is not available" }, 404);
    }

    const expectedPrefix = `${series.producer_id}/${series.id}/artwork/`;
    if (!series.poster_path.startsWith(expectedPrefix) ||
        series.poster_path.includes("..") ||
        series.poster_path.startsWith("/")) {
      return reply(req, { error: "Artwork path is invalid" }, 404);
    }

    const { data: verifiedUpload, error: uploadError } = await admin
      .from("media_upload_requests")
      .select("id")
      .eq("object_path", series.poster_path)
      .eq("producer_id", series.producer_id)
      .eq("series_id", series.id)
      .eq("media_kind", "cover")
      .eq("status", "completed")
      .maybeSingle();

    if (uploadError) throw uploadError;
    if (!verifiedUpload) return reply(req, { error: "Artwork is not verified" }, 404);

    const { data: signed, error: signedError } = await admin.storage
      .from("series-artwork")
      .createSignedUrl(series.poster_path, 90);

    if (signedError || !signed?.signedUrl) throw signedError ?? new Error("Could not sign artwork URL");

    return reply(req, {
      poster_url: signed.signedUrl,
      expires_in: 90,
      series_id: series.id,
    });
  } catch (error) {
    console.error("get-series-artwork-url failed", error instanceof Error ? error.message : "unknown");
    return reply(req, { error: "Could not create artwork URL" }, 500);
  }
}));
