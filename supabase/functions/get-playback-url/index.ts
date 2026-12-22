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

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replaceAll("=", "").replaceAll("+", "-").replaceAll("/", "_");
}

function encodeJson(value: unknown): string {
  return base64Url(new TextEncoder().encode(JSON.stringify(value)));
}

async function createMuxPlaybackToken(playbackId: string, durationSeconds: number): Promise<string> {
  const keyId = Deno.env.get("MUX_SIGNING_KEY_ID");
  const encodedPrivateKey = Deno.env.get("MUX_SIGNING_PRIVATE_KEY");
  if (!keyId || !encodedPrivateKey) throw new Error("Mux signing secrets are not configured");

  // Mux returns the PEM private key base64-encoded. Decode the outer base64,
  // then decode the PKCS#8 DER payload inside the PEM envelope.
  const privateKeyValue = encodedPrivateKey.trim();
  const pem = privateKeyValue.startsWith("-----BEGIN PRIVATE KEY-----")
    ? privateKeyValue
    : atob(privateKeyValue);
  const pemBody = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replaceAll(" ", "").replaceAll("\n", "").replaceAll("\r", "").replaceAll("\t", "");
  if (!pemBody) throw new Error("Mux private key format is invalid");

  const derString = atob(pemBody);
  const der = Uint8Array.from(derString, (character) => character.charCodeAt(0));
  const signingKey = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );

  const now = Math.floor(Date.now() / 1000);
  const safeDuration = Number.isFinite(durationSeconds) && durationSeconds > 0 && durationSeconds <= 21600
    ? Math.ceil(durationSeconds)
    : 1800;
  const header = encodeJson({ alg: "RS256", typ: "JWT" });
  const payload = encodeJson({
    sub: playbackId,
    aud: "v",
    exp: now + safeDuration + 600,
    kid: keyId,
  });
  const unsigned = header + "." + payload;
  const signature = new Uint8Array(await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    signingKey,
    new TextEncoder().encode(unsigned),
  ));
  return unsigned + "." + base64Url(signature);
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
      .select("id, series_id, video_object_path, mux_playback_id, duration_seconds, status")
      .eq("id", episodeId)
      .eq("status", "published")
      .maybeSingle();

    if (episodeError) throw episodeError;
    if (!episode) return reply(req, { error: "Episode not found" }, 404);

    const { data: series, error: seriesError } = await admin
      .from("series")
      .select("id, producer_id, status")
      .eq("id", episode.series_id)
      .eq("status", "published")
      .maybeSingle();

    if (seriesError) throw seriesError;
    if (!series?.producer_id) return reply(req, { error: "Series not found" }, 404);

    // Mux playback IDs are always signed on the server. Never fall back to
    // public playback if a Mux-backed episode is missing its signing secrets.
    if (episode.mux_playback_id) {
      if (!/^[A-Za-z0-9_-]{10,100}$/.test(episode.mux_playback_id)) {
        return reply(req, { error: "Mux playback ID is invalid" }, 500);
      }
      const token = await createMuxPlaybackToken(
        episode.mux_playback_id,
        Number(episode.duration_seconds),
      );
      return reply(req, {
        playback_url: `https://stream.mux.com/${episode.mux_playback_id}.m3u8?token=${encodeURIComponent(token)}`,
        playback_provider: "mux",
        expires_in: (Number(episode.duration_seconds) > 0 ? Number(episode.duration_seconds) : 1800) + 600,
        episode_id: episode.id,
      });
    }

    // Backward-compatible private Supabase Storage playback.
    if (!episode.video_object_path) return reply(req, { error: "Episode media not found" }, 404);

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
      playback_provider: "supabase",
      expires_in: 600,
      episode_id: episode.id,
    });
  } catch (error) {
    console.error("get-playback-url failed", error instanceof Error ? error.message : "unknown");
    const message = error instanceof Error ? error.message : "";
    if (message.includes("Mux signing secrets") || message.includes("Mux private key")) {
      return reply(req, { error: "Mux playback signing is not configured" }, 503);
    }
    return reply(req, { error: "Could not create playback URL" }, 500);
  }
}));
