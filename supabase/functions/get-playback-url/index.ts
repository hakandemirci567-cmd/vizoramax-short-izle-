import { createClient } from "npm:@supabase/supabase-js@2.121.0";
import { SignJWT, importPKCS8 } from "npm:jose@5.9.6";

const allowedOrigins = (Deno.env.get("ALLOWED_ORIGINS") ?? "")
  .split(";").map((value) => value.trim()).filter(Boolean);
const cors = (origin: string | null) => ({
  "Access-Control-Allow-Origin": allowedOrigins.length ? (origin && allowedOrigins.includes(origin) ? origin : "") : "*",
  "Access-Control-Allow-Headers": "authorization, apikey, x-client-info, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Cache-Control": "no-store",
  "Vary": "Origin",
});
const respond = (body: Record<string, unknown>, status = 200, origin: string | null = null) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors(origin), "Content-Type": "application/json" },
  });

function concatBytes(...parts: Uint8Array[]) {
  const total = parts.reduce((sum, part) => sum + part.length, 0);
  const output = new Uint8Array(total);
  let offset = 0;
  for (const part of parts) { output.set(part, offset); offset += part.length; }
  return output;
}
function derLength(length: number) {
  if (length < 128) return Uint8Array.of(length);
  const bytes: number[] = [];
  let value = length;
  while (value > 0) { bytes.unshift(value & 255); value >>>= 8; }
  return Uint8Array.of(0x80 | bytes.length, ...bytes);
}
function der(tag: number, value: Uint8Array) {
  return concatBytes(Uint8Array.of(tag), derLength(value.length), value);
}
function toPkcs8Pem(secretValue: string) {
  const trimmed = secretValue.trim();
  const pem = trimmed.startsWith("-----BEGIN") ? trimmed : atob(trimmed.replace(/\s/g, ""));
  if (pem.includes("-----BEGIN PRIVATE KEY-----")) return pem;
  const match = pem.match(/-----BEGIN RSA PRIVATE KEY-----([\s\S]+?)-----END RSA PRIVATE KEY-----/);
  if (!match) throw new Error("Mux signing key must be a base64-encoded PEM private key.");
  const raw = atob(match[1].replace(/\s/g, ""));
  const pkcs1 = Uint8Array.from(raw, (char) => char.charCodeAt(0));
  const rsaOid = Uint8Array.of(0x06,0x09,0x2a,0x86,0x48,0x86,0xf7,0x0d,0x01,0x01,0x01);
  const algorithm = der(0x30, concatBytes(rsaOid, Uint8Array.of(0x05,0x00)));
  const version = der(0x02, Uint8Array.of(0x00));
  const privateKey = der(0x04, pkcs1);
  const pkcs8 = der(0x30, concatBytes(version, algorithm, privateKey));
  let binary = "";
  for (let i = 0; i < pkcs8.length; i += 0x8000) {
    binary += String.fromCharCode(...pkcs8.subarray(i, i + 0x8000));
  }
  const base64 = btoa(binary).match(/.{1,64}/g)?.join("\n") ?? "";
  return "-----BEGIN PRIVATE KEY-----\n" + base64 + "\n-----END PRIVATE KEY-----";
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  if (origin && allowedOrigins.length && !allowedOrigins.includes(origin)) {
    return respond({ error: "Origin is not allowed." }, 403, origin);
  }
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors(origin) });
  if (req.method !== "POST") return respond({ error: "Method not allowed." }, 405, origin);

  try {
    const authorization = req.headers.get("authorization") ?? "";
    const token = authorization.startsWith("Bearer ") ? authorization.slice(7) : "";
    if (!token) return respond({ error: "Giriş yapmanız gerekiyor." }, 401, origin);

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const publicKey = Deno.env.get("SUPABASE_ANON_KEY") || Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const muxKeyId = Deno.env.get("MUX_SIGNING_KEY_ID");
    const muxPrivateKey = Deno.env.get("MUX_SIGNING_PRIVATE_KEY_BASE64");
    if (!supabaseUrl || !publicKey || !serviceKey || !muxKeyId || !muxPrivateKey) {
      console.error("Playback function is missing one or more required secrets.");
      return respond({ error: "Video hizmeti henüz yapılandırılmadı." }, 503, origin);
    }

    const authClient = createClient(supabaseUrl, publicKey, {
      global: { headers: { Authorization: `Bearer ${token}` } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: authData, error: authError } = await authClient.auth.getUser(token);
    const user = authData?.user;
    if (authError || !user) return respond({ error: "Oturum doğrulanamadı." }, 401, origin);
    if (!user.email_confirmed_at) {
      return respond({ error: "Video izlemek için e-posta doğrulaması gereklidir." }, 403, origin);
    }

    const body = await req.json().catch(() => ({}));
    const episodeId = typeof body?.episode_id === "string" ? body.episode_id : "";
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(episodeId)) {
      return respond({ error: "Geçerli bir bölüm kimliği gönderilmedi." }, 400, origin);
    }

    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data: episode, error: episodeError } = await admin
      .from("episodes")
      .select("id,series_id,status,mux_playback_id")
      .eq("id", episodeId)
      .maybeSingle();
    if (episodeError) {
      console.error("Episode lookup failed:", episodeError.message);
      return respond({ error: "Bölüm bilgisi alınamadı." }, 500, origin);
    }
    if (!episode || episode.status !== "published" || !episode.mux_playback_id) {
      return respond({ error: "Bu bölüm henüz izlemeye hazır değil." }, 404, origin);
    }

    const { data: series, error: seriesError } = await admin
      .from("series")
      .select("id,status")
      .eq("id", episode.series_id)
      .maybeSingle();
    if (seriesError) {
      console.error("Series lookup failed:", seriesError.message);
      return respond({ error: "Dizi bilgisi alınamadı." }, 500, origin);
    }
    if (!series || series.status !== "published") {
      return respond({ error: "Bu dizi şu anda yayında değil." }, 404, origin);
    }

    const privateKeyPem = toPkcs8Pem(muxPrivateKey);
    const signingKey = await importPKCS8(privateKeyPem, "RS256");
    const expiresAt = Math.floor(Date.now() / 1000) + 2 * 60 * 60;
    const signedToken = await new SignJWT({ aud: "v", kid: muxKeyId })
      .setProtectedHeader({ alg: "RS256", typ: "JWT" })
      .setSubject(episode.mux_playback_id)
      .setExpirationTime(expiresAt)
      .sign(signingKey);

    return respond({
      playbackUrl: `https://stream.mux.com/${episode.mux_playback_id}.m3u8?token=${signedToken}`,
      expiresAt: new Date(expiresAt * 1000).toISOString(),
    }, 200, origin);
  } catch (error) {
    console.error("Playback URL generation failed:", error);
    return respond({ error: "Güvenli video bağlantısı oluşturulamadı." }, 500, origin);
  }
});
