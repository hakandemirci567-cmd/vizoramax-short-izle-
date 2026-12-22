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

function hasValidSignature(bytes: Uint8Array, contentType: string): boolean {
  const ascii = (start: number, length: number) =>
    String.fromCharCode(...bytes.slice(start, start + length));

  if (contentType === "video/mp4" || contentType === "video/quicktime") {
    return bytes.length >= 12 && ascii(4, 4) === "ftyp";
  }
  if (contentType === "video/webm") {
    return bytes.length >= 4 && bytes[0] === 0x1a && bytes[1] === 0x45 &&
      bytes[2] === 0xdf && bytes[3] === 0xa3;
  }
  if (contentType === "image/jpeg") {
    return bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff;
  }
  if (contentType === "image/png") {
    return bytes.length >= 8 &&
      [0x89,0x50,0x4e,0x47,0x0d,0x0a,0x1a,0x0a].every((v,i)=>bytes[i]===v);
  }
  if (contentType === "image/webp") {
    return bytes.length >= 12 && ascii(0,4) === "RIFF" && ascii(8,4) === "WEBP";
  }
  return false;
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
    const uploadId = typeof body?.upload_id === "string" ? body.upload_id : "";
    if (!uploadId) return reply(req, { error: "Upload ID required" }, 400);

    const admin = ctx.supabaseAdmin;
    const { data: ticket, error: ticketError } = await admin
      .from("media_upload_requests")
      .select("*")
      .eq("id", uploadId)
      .eq("user_id", user.id)
      .eq("status", "pending")
      .maybeSingle();

    if (ticketError) throw ticketError;
    if (!ticket) return reply(req, { error: "Upload ticket not found" }, 404);
    if (new Date(ticket.expires_at).getTime() <= Date.now()) {
      await admin.from("media_upload_requests").update({ status: "expired" }).eq("id", uploadId);
      return reply(req, { error: "Upload ticket expired" }, 410);
    }

    const { data: producer, error: producerError } = await admin
      .from("producer_profiles")
      .select("id")
      .eq("id", ticket.producer_id)
      .eq("user_id", user.id)
      .eq("account_status", "active")
      .maybeSingle();

    if (producerError) throw producerError;
    if (!producer) return reply(req, { error: "Creator access is no longer active" }, 403);

    const { data: series, error: seriesError } = await admin
      .from("series")
      .select("id, producer_id, status")
      .eq("id", ticket.series_id)
      .eq("producer_id", producer.id)
      .maybeSingle();

    if (seriesError) throw seriesError;
    if (!series || !["draft", "published"].includes(series.status)) {
      return reply(req, { error: "Series is no longer available" }, 404);
    }

    if (ticket.media_kind === "video") {
      const { data: episode, error: episodeError } = await admin
        .from("episodes")
        .select("id, series_id, status")
        .eq("id", ticket.episode_id)
        .eq("series_id", series.id)
        .eq("status", "draft")
        .maybeSingle();

      if (episodeError) throw episodeError;
      if (!episode) return reply(req, { error: "Draft episode not found" }, 404);
    } else if (series.status !== "draft") {
      return reply(req, { error: "Artwork changes to published series require review" }, 409);
    }

    const { data: info, error: infoError } = await admin.storage
      .from(ticket.bucket_id)
      .info(ticket.object_path);

    if (infoError || !info) return reply(req, { error: "Uploaded file not found" }, 409);

    const actualSize = Number(info.size);
    const actualType = String(info.contentType ?? "").toLowerCase();
    if (actualSize !== Number(ticket.declared_size_bytes) || actualType !== ticket.content_type) {
      await admin.storage.from(ticket.bucket_id).remove([ticket.object_path]);
      await admin.from("media_upload_requests").update({
        status: "rejected",
        rejection_reason: "Uploaded size or MIME metadata did not match the upload ticket",
      }).eq("id", uploadId);
      return reply(req, { error: "Uploaded file failed metadata validation" }, 422);
    }

    const { data: signedRead, error: signReadError } = await admin.storage
      .from(ticket.bucket_id)
      .createSignedUrl(ticket.object_path, 60);

    if (signReadError || !signedRead?.signedUrl) throw signReadError ?? new Error("Could not inspect upload");

    const rangeResponse = await fetch(signedRead.signedUrl, {
      headers: { Range: "bytes=0-31" },
    });

    if (rangeResponse.status !== 206) {
      return reply(req, { error: "Storage did not support safe partial-file inspection" }, 502);
    }

    const signatureBytes = new Uint8Array(await rangeResponse.arrayBuffer());
    if (!hasValidSignature(signatureBytes, actualType)) {
      await admin.storage.from(ticket.bucket_id).remove([ticket.object_path]);
      await admin.from("media_upload_requests").update({
        status: "rejected",
        rejection_reason: "File signature did not match declared MIME type",
      }).eq("id", uploadId);
      return reply(req, { error: "File signature validation failed" }, 422);
    }

    if (ticket.media_kind === "video") {
      const { data: updatedEpisode, error: updateError } = await admin
        .from("episodes")
        .update({ video_object_path: ticket.object_path })
        .eq("id", ticket.episode_id)
        .eq("series_id", ticket.series_id)
        .eq("status", "draft")
        .select("id")
        .maybeSingle();

      if (updateError) throw updateError;
      if (!updatedEpisode) return reply(req, { error: "Episode changed during upload" }, 409);
    } else {
      const { data: updatedSeries, error: updateError } = await admin
        .from("series")
        .update({ poster_path: ticket.object_path })
        .eq("id", ticket.series_id)
        .eq("producer_id", ticket.producer_id)
        .eq("status", "draft")
        .select("id")
        .maybeSingle();

      if (updateError) throw updateError;
      if (!updatedSeries) return reply(req, { error: "Series changed during upload" }, 409);
    }

    const { error: finishError } = await admin
      .from("media_upload_requests")
      .update({
        status: "completed",
        actual_size_bytes: actualSize,
        completed_at: new Date().toISOString(),
      })
      .eq("id", uploadId);

    if (finishError) throw finishError;

    return reply(req, {
      success: true,
      upload_id: uploadId,
      media_kind: ticket.media_kind,
      status: "completed",
      validation: "metadata-and-file-signature",
      note: "This check is not a malware scan or video transcode. Keep the episode in draft/review until media processing is completed.",
    });
  } catch (error) {
    console.error("complete-media-upload failed", error instanceof Error ? error.message : "unknown");
    return reply(req, { error: "Upload verification failed" }, 500);
  }
}));
