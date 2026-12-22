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
    const episodeId = typeof body?.episode_id === "string" ? body.episode_id : "";
    if (!episodeId) return reply(req, { error: "Episode ID required" }, 400);

    const admin = ctx.supabaseAdmin;
    const { data: episode, error: episodeError } = await admin
      .from("episodes")
      .select("id, series_id, video_object_path, status")
      .eq("id", episodeId)
      .eq("status", "published")
      .maybeSingle();

    if (episodeError) throw episodeError;
    if (!episode?.video_object_path) return reply(req, { error: "Episode not found" }, 404);

    const { data: series, error: seriesError } = await admin
      .from("series")
      .select("id, producer_id, status")
      .eq("id", episode.series_id)
      .eq("status", "published")
      .maybeSingle();

    if (seriesError) throw seriesError;
    if (!series?.producer_id) return reply(req, { error: "Series not found" }, 404);

    const expectedPrefix = `${series.producer_id}/${series.id}/${episode.id}/`;
    if (!episode.video_object_path.startsWith(expectedPrefix) ||
        episode.video_object_path.includes("..") ||
        episode.video_object_path.startsWith("/")) {
      return reply(req, { error: "Media path is invalid" }, 404);
    }

    const { data: verifiedUpload, error: uploadError } = await admin
      .from("media_upload_requests")
      .select("id")
      .eq("object_path", episode.video_object_path)
      .eq("producer_id", series.producer_id)
      .eq("series_id", series.id)
      .eq("episode_id", episode.id)
      .eq("media_kind", "video")
      .eq("status", "completed")
      .maybeSingle();

    if (uploadError) throw uploadError;
    if (!verifiedUpload) return reply(req, { error: "Media is not verified for playback" }, 404);

    const { data: signed, error: signedError } = await admin.storage
      .from("series-source")
      .createSignedUrl(episode.video_object_path, 600);

    if (signedError || !signed?.signedUrl) throw signedError ?? new Error("Could not sign playback URL");

    return reply(req, {
      playback_url: signed.signedUrl,
      expires_in: 600,
      episode_id: episode.id,
    });
  } catch (error) {
    console.error("get-playback-url failed", error instanceof Error ? error.message : "unknown");
    return reply(req, { error: "Could not create playback URL" }, 500);
  }
}));
