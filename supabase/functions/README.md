# VizoraMax Short — Edge Functions

## Current status
These function sources are prepared on `jarvis/platform-integration-audit`. They are **not deployed** to the Supabase project yet. Do not publish them until the staging checklist below passes.

## Functions
- `create-media-upload`: requires a verified user and active producer account; creates a 2-hour signed upload ticket, enforces per-user upload quotas, and records the ticket in the server-only `media_upload_requests` table.
- `complete-media-upload`: verifies ticket ownership/expiry, object existence, actual size, MIME metadata and initial file signature; then records the object path on the draft episode or series.
- `get-playback-url`: requires a verified user, checks that the episode and series are published and that the upload ledger is complete, then returns a 90-second signed URL from the private `series-source` bucket.
- `get-series-artwork-url`: returns a 90-second signed poster URL for a published series or its owning producer's draft series.
- `get-series-artwork-url`: signs a private poster URL for a published series or the owning producer's draft series.

## Storage buckets
- `series-source`: private source videos, 512 MiB per object.
- `series-artwork`: private cover images, 10 MiB per object.
- `series-streams`: private HLS output bucket reserved for the future transcoding pipeline. No transcoder writes to it yet.

All buckets are private. There are no client-facing policies on `storage.objects`; upload and signed URL creation are performed by Edge Functions using the server SDK. All four functions require a valid user JWT at the gateway and use `withSupabase({ auth: 'user' })` inside the handler.

## Authentication
The functions use `npm:@supabase/server` and validate user sessions inside the handler. Gateway JWT verification remains enabled (`verify_jwt = true`) for every user-facing function; the publishable key is sent in `apikey` while the user's session JWT is sent in `Authorization`. The server SDK resolves the newer publishable/secret key model and provides an RLS-scoped user client plus a server-only admin client. Never add a secret key to the browser or repository.

## Video upload protocol
- Video uploads use TUS resumable upload. The signed upload token is sent as `x-signature`; the returned endpoint is the project's direct Storage hostname.
- Artwork uses `uploadToSignedUrl`.
- After the client finishes uploading, it must call `complete-media-upload` with `upload_id`.
- Playback and poster URLs expire after 90 seconds and must not be persisted by the client.

## Remaining release gates
- Test with a real verified creator account and a draft series/episode.
- Verify cross-account upload attempts are rejected.
- Test TUS resume, interrupted uploads, expired tickets, MIME mismatch, size mismatch and malformed file signatures.
- Add malware scanning and a trusted ffprobe/transcoding pipeline before accepting public release. The current signature check is not an antivirus scan.
- Produce HLS renditions into `series-streams`, then update playback signing to use the HLS master playlist.
- Test mobile playback and signed URL renewal.
- Deploy only after these tests; the current live Supabase project has no deployed Edge Functions.
