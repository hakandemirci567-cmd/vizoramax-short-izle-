import { createClient } from "npm:@supabase/supabase-js@2.121.0";
import { SignJWT, importPKCS8 } from "npm:jose@5.9.6";

const allowedOrigins = (Deno.env.get("ALLOWED_ORIGINS") ?? "").split(";").map(v => v.trim()).filter(Boolean);
const cors = (origin: string | null) => ({
  "Access-Control-Allow-Origin": allowedOrigins.length ? (origin && allowedOrigins.includes(origin) ? origin : "") : "*",
  "Access-Control-Allow-Headers": "authorization, apikey, x-client-info, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Cache-Control": "no-store",
  "Vary": "Origin",
});
const respond = (body: Record<string, unknown>, status = 200, origin: string | null = null) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors(origin), "Content-Type": "application/json" } });

function decodeClaims(token: string): Record<string, unknown> {
  const part = token.split(".")[1];
  if (!part) throw new Error("Invalid JWT");
  const normalized = part.replace(/-/g, "+").replace(/_/g, "/");
  return JSON.parse(atob(normalized.padEnd(Math.ceil(normalized.length / 4) * 4, "=")));
}
function concatBytes(...parts: Uint8Array[]) {
  const output = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let offset = 0;
  for (const part of parts) { output.set(part, offset); offset += part.length; }
  return output;
}
function derLength(length: number) {
  if (length < 128) return Uint8Array.of(length);
  const bytes: number[] = []; let n = length;
  while (n > 0) { bytes.unshift(n & 255); n >>>= 8; }
  return Uint8Array.of(0x80 | bytes.length, ...bytes);
}
function der(tag: number, value: Uint8Array) {
  return concatBytes(Uint8Array.of(tag), derLength(value.length), value);
}
function toPkcs8Pem(value: string) {
  const trimmed = value.trim();
  const pem = trimmed.startsWith("-----BEGIN") ? trimmed : atob(trimmed.replace(/\s/g, ""));
  if (pem.includes("-----BEGIN PRIVATE KEY-----")) return pem;
  const match = pem.match(/-----BEGIN RSA PRIVATE KEY-----([\s\S]+?)-----END RSA PRIVATE KEY-----/);
  if (!match) throw new Error("Invalid Mux signing key format.");
  const raw = atob(match[1].replace(/\s/g, ""));
  const pkcs1 = Uint8Array.from(raw, c => c.charCodeAt(0));
  const oid = Uint8Array.of(0x06,0x09,0x2a,0x86,0x48,0x86,0xf7,0x0d,0x01,0x01,0x01);
  const algorithm = der(0x30, concatBytes(oid, Uint8Array.of(0x05,0x00)));
  const pkcs8 = der(0x30, concatBytes(der(0x02, Uint8Array.of(0)), algorithm, der(0x04, pkcs1)));
  let binary = "";
  for (let i = 0; i < pkcs8.length; i += 0x8000) binary += String.fromCharCode(...pkcs8.subarray(i, i + 0x8000));
  return "-----BEGIN PRIVATE KEY-----\n" + (btoa(binary).match(/.{1,64}/g) ?? []).join("\n") + "\n-----END PRIVATE KEY-----";
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  if (origin && allowedOrigins.length && !allowedOrigins.includes(origin)) return respond({ error: "Origin is not allowed." }, 403, origin);
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors(origin) });
  if (req.method !== "POST") return respond({ error: "Method not allowed." }, 405, origin);

  try {
    const authHeader = req.headers.get("authorization") ?? "";
    const token = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
    if (!token) return respond({ error: "Oturum gerekli." }, 401, origin);

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") || Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const muxKeyId = Deno.env.get("MUX_SIGNING_KEY_ID");
    const muxPrivateKey = Deno.env.get("MUX_SIGNING_PRIVATE_KEY_BASE64");
    if (!supabaseUrl || !anonKey || !serviceKey || !muxKeyId || !muxPrivateKey) {
      console.error("Preview playback function is missing required configuration.");
      return respond({ error: "Ön izleme hizmeti yapılandırılmadı." }, 503, origin);
    }

    const auth = createClient(supabaseUrl, anonKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: authData, error: authError } = await auth.auth.getUser(token);
    const user = authData?.user;
    if (authError || !user) return respond({ error: "Oturum doğrulanamadı." }, 401, origin);
    if (!user.email_confirmed_at) return respond({ error: "E-posta doğrulaması gerekli." }, 403, origin);

    const claims = decodeClaims(token);
    if (claims.aal !== "aal2") return respond({ error: "Ön izleme için MFA ile yönetici oturumu gerekli." }, 403, origin);

    const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: role, error: roleError } = await admin.from("user_roles")
      .select("role").eq("user_id", user.id).eq("role", "admin").maybeSingle();
    if (roleError) {
      console.error("Admin role lookup failed:", roleError.message);
      return respond({ error: "Yönetici yetkisi doğrulanamadı." }, 500, origin);
    }
    if (!role) return respond({ error: "Bu ön izleme yalnızca yetkili yöneticilere açıktır." }, 403, origin);

    const body = await req.json().catch(() => ({}));
    const playbackId = typeof body?.playback_id === "string" ? body.playback_id.trim() : "";
    if (!/^[A-Za-z0-9_-]{10,128}$/.test(playbackId)) return respond({ error: "Geçersiz playback ID." }, 400, origin);

    const signingKey = await importPKCS8(toPkcs8Pem(muxPrivateKey), "RS256");
    const expiresAt = Math.floor(Date.now() / 1000) + 15 * 60;
    const signedToken = await new SignJWT({ aud: "v", kid: muxKeyId })
      .setProtectedHeader({ alg: "RS256", typ: "JWT" })
      .setSubject(playbackId)
      .setExpirationTime(expiresAt)
      .sign(signingKey);

    return respond({
      playbackUrl: `https://stream.mux.com/${playbackId}.m3u8?token=${signedToken}`,
      expiresAt: new Date(expiresAt * 1000).toISOString(),
      previewOnly: true,
    }, 200, origin);
  } catch (error) {
    console.error("Preview playback URL generation failed:", error);
    return respond({ error: "Güvenli ön izleme bağlantısı oluşturulamadı." }, 500, origin);
  }
});
