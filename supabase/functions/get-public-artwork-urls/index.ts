import { createClient } from "npm:@supabase/supabase-js@2.121.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, x-client-info, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Cache-Control": "no-store",
};

const respond = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return respond({ error: "Method not allowed." }, 405);

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceKey) {
      console.error("Artwork endpoint is missing Supabase service configuration.");
      return respond({ error: "Görsel hizmeti henüz yapılandırılmadı." }, 503);
    }

    const body = await req.json().catch(() => ({}));
    const requested = Array.isArray(body?.paths) ? body.paths : [];
    const paths = [...new Set(requested.filter(
      (path: unknown): path is string =>
        typeof path === "string" &&
        path.length > 0 &&
        path.length <= 512 &&
        !path.startsWith("/") &&
        !path.includes("..") &&
        !/^https?:\/\//i.test(path),
    ))].slice(0, 100);

    if (!paths.length) return respond({ artwork: {} });

    const admin = createClient(supabaseUrl, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    // Only sign paths currently referenced by published series.
    const { data: published, error: lookupError } = await admin
      .from("series")
      .select("poster_path")
      .eq("status", "published")
      .not("poster_path", "is", null);

    if (lookupError) {
      console.error("Published artwork lookup failed:", lookupError.message);
      return respond({ error: "Görsel bilgileri alınamadı." }, 500);
    }

    const allowed = new Set((published ?? []).map((row) => row.poster_path).filter(Boolean));
    const approvedPaths = paths.filter((path) => allowed.has(path));
    if (!approvedPaths.length) return respond({ artwork: {} });

    const { data: signed, error: signingError } = await admin.storage
      .from("series-artwork")
      .createSignedUrls(approvedPaths, 3600);

    if (signingError) {
      console.error("Artwork signing failed:", signingError.message);
      return respond({ error: "Görsel bağlantıları oluşturulamadı." }, 500);
    }

    const artwork: Record<string, string> = {};
    for (const item of signed ?? []) {
      if (item.path && item.signedUrl) artwork[item.path] = item.signedUrl;
    }
    return respond({ artwork });
  } catch (error) {
    console.error("Artwork URL generation failed:", error);
    return respond({ error: "Görsel bağlantıları oluşturulamadı." }, 500);
  }
});
