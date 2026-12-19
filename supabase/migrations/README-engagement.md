# VizoraMax Short — engagement analytics migration

This migration adds the first database layer for episode views, active viewers, and the series ranking periods.

## What it adds

- `episode_view_sessions`: one live playback session per episode, with a heartbeat timestamp.
- `episode_view_events`: a qualified view event after a session has remained active for at least 30 seconds. A session contributes at most one event per episode per UTC day.
- `heartbeat_episode_view(episode_id, session_id)`: update the playback heartbeat and return the series total view count, active viewer count, and whether this session qualified.
- `get_series_engagement(series_id)`: read aggregate counts for a published series.
- `get_catalogue_engagement(series_ids)`: fetch total qualified views and recent active playback sessions for up to 100 published series in one request, for catalogue cards.
- `get_series_ranking(period_days, result_limit)`: rank published series for 1, 7, 20, 30, or 0 days (all time).
- `cleanup_stale_episode_view_sessions()`: remove expired session rows. This is intentionally not executable by browser roles.

## Important security and launch notes

1. This migration is **not deployed** by committing it to GitHub. It must be reviewed and applied to the correct Supabase project.
2. Before production, route heartbeat calls through a Supabase Edge Function. Add per-IP/device rate limits, bot filtering, request validation, and monitoring. A client-provided UUID is a session identifier, not proof of a human viewer; direct RPC access alone is not fraud-proof.
3. The browser must create a random UUID for each playback session and send a heartbeat about every 30 seconds while the episode is actually playing. Stop heartbeats when playback ends or the page is backgrounded. The active count uses a 90-second freshness window.
4. A qualified view is recorded after 30 seconds of accumulated recent playback heartbeats. Each heartbeat adds only the elapsed time since the previous heartbeat when that gap is at most 45 seconds, so a long pause/background gap does not qualify a view by wall-clock time. Repeated sessions from the same identifier are de-duplicated per episode per UTC day.
5. Schedule the cleanup function from a trusted database scheduler or server. Do not expose it to anonymous or authenticated browser users.
6. The functions only return data for published series/episodes. Existing RLS policies remain in force for the underlying catalogue tables.

## Ranking period mapping

| UI filter | RPC `p_period_days` |
| --- | ---: |
| Son 24 saat / günlük | 1 |
| Son 7 gün / haftalık | 7 |
| Son 20 gün | 20 |
| Son 30 gün / aylık | 30 |
| Tüm zamanlar | 0 |

## Next integration work

- Add the Edge Function that validates and rate-limits heartbeat calls.
- The frontend player now sends a heartbeat on active playback and every 30 seconds, and pauses heartbeats when playback pauses, the page is hidden, or the episode ends. Apply migrations `202612190004_accumulate_active_playback_time.sql` and `202612190006_playing_state_heartbeat.sql` so the database qualifies accumulated active time rather than wall-clock time and knows whether the player is currently playing.
- The catalogue now batches engagement reads through `get_catalogue_engagement` and displays active playback sessions plus qualified total views on published-series cards. Counts refresh every 60 seconds while the page is visible. Apply migration `202612190005_catalogue_engagement_rpc.sql` after the earlier migrations.
- Connect the ranking screen to `get_series_ranking`.
- Add automated tests for unpublished content, repeated sessions, period boundaries, and stale-session cleanup.
- Verify the queries with realistic traffic before presenting counts as live public metrics.


## Server-side heartbeat hardening

The browser must call `/functions/v1/episode-heartbeat`, not the database heartbeat RPC directly.

Apply migrations in filename order (now 001–007). The catalogue compatibility migration (`202612190003_catalogue_categories.sql`) adds the `series.category` field used by the current site catalogue; existing series default to `Dram` until their category is updated. The first migration now grants `heartbeat_episode_view` only to `service_role`; the second adds a hashed-key minute-window limiter. Deploy the Edge Function at `supabase/functions/episode-heartbeat/index.ts` and configure these Edge Function secrets:

- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY` (server-side secret only; never put it in website JavaScript)
- `ALLOWED_ORIGINS` (comma-separated exact production origins, e.g. `https://www.example.com,https://example.com`)
- `VIDEO_BUCKET` (private Supabase Storage bucket name used for episode video objects; required by the `episode-playback-url` function)

The function applies a basic limit of 60 requests per IP hash and 10 per playback-session hash per minute. It stores only SHA-256 hashes in the rate-limit table. This is a baseline control, not complete bot/fraud prevention: add CDN/WAF controls, monitoring, abuse review, and periodic cleanup before production scale. CORS is not an authentication or anti-bot boundary. The separate `episode-playback-url` Edge Function also uses the same rate-limit table with a 30-request-per-minute IP limit.

The player sends a heartbeat approximately every 30 seconds while playback is genuinely active and sends an explicit `is_playing=false` state on pause, hidden page, end, or exit. The database adds elapsed time only when the previous heartbeat was marked as playing; this avoids counting short pause intervals as watch time. Catalogue cards read aggregate metrics through the batched read-only RPC and refresh periodically while visible. Edge Function errors are logged without interrupting playback. Do not show demo values as real analytics.


## Frontend ranking configuration

The ranking screen is present in `index.html` and calls the read-only `get_series_ranking` RPC. It intentionally displays no fabricated counts when the public Supabase configuration is missing.

Before enabling it, inject this object in a small script tag **before** the main inline application script:

```html
<script>
  window.VIZORAMAX_SUPABASE = {
    url: "https://YOUR_PROJECT_REF.supabase.co",
    anonKey: "YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY"
  };
</script>
```

Use only the project's publishable/anon key. Never put `service_role`, secret API keys, database passwords, or Edge Function secrets in website code. The public key is safe to expose only because the database grants and RLS policies are configured correctly. The ranking RPC is granted to anonymous and authenticated roles and returns published series only.

The current ranking poster renderer displays a remote HTTPS `cover_path`; storage object paths need a separately configured public cover-art bucket/URL resolver before they can be rendered. Video files must not be made public merely to enable ranking thumbnails.

The ranking page supports periods 1, 7, 20, 30 and 0 (all time). Until the migrations are applied and this public configuration is provided, the page shows a clear connection notice and no example numbers.


## Published catalogue read integration

The current `index.html` also reads the public catalogue from `public.series` and its related `public.episodes` rows when `window.VIZORAMAX_SUPABASE` is configured. It requests only published series and published episodes, maps database UUIDs into the site's existing series/episode model, and keeps local preview entries separate from the local admin editor. Local preview saves exclude remotely loaded catalogue rows.

For catalogue covers, `cover_path` is currently used only when it is a complete HTTPS URL; relative cover-art object paths still need a public cover-art URL resolver. For private episode videos, the player now accepts a Storage object path in `video_asset_path` and requests a short-lived signed URL from `supabase/functions/episode-playback-url/index.ts`. Deploy this function, set `VIDEO_BUCKET` to the private bucket name, and keep the bucket private. The function verifies that the episode and its series are published before creating a 5-minute signed URL. Never make episode video buckets public as a shortcut. The browser-side admin form remains a local preview tool and cannot publish catalogue records to Supabase.


## Catalogue card engagement metrics

Apply `202612190005_catalogue_engagement_rpc.sql` after migration 004. Then apply `202612190006_playing_state_heartbeat.sql`, which updates both public engagement readers to count only sessions marked as actively playing. The `get_catalogue_engagement(uuid[])` RPC accepts up to 100 published series UUIDs and returns one row per requested published series, including zero counts when there are no qualified views yet. The browser batches larger catalogues into groups of 100 and makes one request per batch. It displays active playback sessions (heartbeat freshness window: 90 seconds) and qualified total views on cards, then refreshes every 60 seconds while the page is visible. These are session-level estimates, not verified unique human identities; do not market them as fraud-proof unique viewers.


## Explicit playing/paused state

Migration `202612190006_playing_state_heartbeat.sql` adds `is_playing` to playback sessions and replaces the heartbeat RPC with a three-argument version. The Edge Function requires a boolean `is_playing` field. The browser sends `true` when playback starts and on periodic heartbeats; it sends `false` on pause, page backgrounding, episode end, and player exit. Active viewer counts now include only sessions marked as playing with a heartbeat in the last 90 seconds. Apply migration 006 after 005 and redeploy the updated Edge Function before enabling the updated frontend.


## Private episode playback URLs

Deploy `supabase/functions/episode-playback-url/index.ts` as the `episode-playback-url` Supabase Edge Function alongside `episode-heartbeat`. Configure the same `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, and `ALLOWED_ORIGINS` secrets, plus `VIDEO_BUCKET` containing the private Storage bucket name. Store each episode's object key (not a public URL and not a bucket prefix) in `episodes.video_asset_path`. The endpoint checks that both episode and series are published, applies a hashed-IP rate limit, and returns a 5-minute signed URL. The browser requests this URL when a remote episode is selected; service-role credentials remain server-side. This first version assumes published episodes are publicly watchable; VIP entitlement enforcement must be added before introducing paid-only episodes.


## Episode access tiers and VIP playback enforcement

Apply `202612190007_episode_access_tiers.sql` after migrations 001–006. It adds `episodes.access_tier` with `free` as the safe default and `vip` for subscriber-only episodes.

The `episode-playback-url` Edge Function now checks VIP episodes on the server:
- Free episodes remain available without signing in.
- VIP episodes require a valid Supabase access token.
- The server verifies the token with Supabase Auth and checks for an `active` membership whose `current_period_end` is still in the future.
- A client-provided VIP flag is never accepted.
- Membership rows must only be created/updated by a verified payment webhook or another trusted server process. Do not manually trust browser writes or mark a user VIP from frontend code.

This is entitlement enforcement, not a complete payment integration. Payment checkout, provider webhook signature verification, cancellation/refund handling, and user sign-in UI still need to be connected before VIP can be sold. Until then, leave all episodes at the default `free` tier.


## Secure admin catalogue publishing

Deploy `supabase/functions/admin-catalogue/index.ts` as the `admin-catalogue` Edge Function. It supports controlled `save_series` and `save_episode` operations. Every request must carry a valid Supabase Auth access token for a user whose trusted `app_metadata.role` is exactly `admin`. The role must be assigned only through a trusted Supabase dashboard/server process; never allow a browser to write `app_metadata` or grant itself admin.

The function validates fields, records an audit event, and uses the service-role key only on the server. Publishing an episode requires its parent series to be published and a private Storage object key to be present. Episode access tier is restricted to `free` or `vip`. The browser must call this function, not write catalogue tables with a service key.

This is the secure server endpoint foundation, not a finished admin dashboard. The public site still needs a real sign-in flow and a protected management interface that calls this function. Producer self-service uploads, review queues, media upload policies, and role-management UI remain future work.


## Admin dashboard connection

The site now includes a protected admin sign-in and catalogue editor in the existing content-management view. It signs in through Supabase Auth, checks the trusted `app_metadata.role = admin` claim, and keeps the access token in page memory only (it is not persisted in localStorage). The dashboard calls the `admin-catalogue` Edge Function for catalogue listing and create/update operations. It supports series metadata and episode metadata, including draft/review/published status and free/VIP access tier.

Before this interface can work on the deployed site:

1. Apply migrations 001–007 to the intended Supabase project.
2. Deploy `episode-heartbeat`, `episode-playback-url`, and `admin-catalogue`.
3. Set `ALLOWED_ORIGINS` on all relevant functions to the exact production website origins.
4. Inject `window.VIZORAMAX_SUPABASE = { url, anonKey }` before the site's main inline application script. Use only the public anon/publishable key.
5. Assign `app_metadata.role = admin` to the intended administrator through a trusted Supabase dashboard/server-side process. Never grant this role from a browser.
6. Create the private video Storage bucket and upload episode objects. The episode form accepts a private object key, not a public video URL.

The admin dashboard does not upload video files yet; media upload UI, resumable uploads, file validation/transcoding, poster object storage and cover-image URL resolution are still separate work. The login UI cannot be used until the Supabase public config and deployed Edge Function are available. A real payment provider/webhook is still required before setting any user membership to active.


## Administrator-only media upload token service

Deploy `supabase/functions/admin-media-upload-url/index.ts` as `admin-media-upload-url`. It verifies the Supabase Auth access token on the server and requires the trusted `app_metadata.role = admin` claim before issuing a one-object signed upload token. The server generates an unguessable object path; the browser cannot choose arbitrary bucket paths or overwrite an existing object.

Configure these secrets:
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY` (server only)
- `ALLOWED_ORIGINS` (exact site origins)
- `VIDEO_BUCKET` (private bucket for episode videos)
- `POSTER_BUCKET` (poster bucket; public read is needed for public catalogue posters)

Create both Storage buckets before using the endpoint. Keep the video bucket private. Configure a strict per-bucket maximum file size in Supabase Storage: the video bucket should use the maximum approved by the business and the project's plan; the poster bucket should have a small image limit (for example 10 MB). The function accepts only MP4/WebM video MIME types and JPEG/PNG/WebP poster MIME types, but browser-provided MIME metadata is not a malware scan or proof of file contents. Validate/transcode media and inspect uploads before publishing.

For episode videos, use Supabase Storage's TUS resumable upload protocol and send the returned signed token in the `x-signature` header. Supabase recommends resumable uploads for files above 6 MB or unreliable networks; the upload URL/chunk flow is resumable. For posters, use the normal signed upload flow with the returned path and token. Never expose the service-role key in the browser.

This commit adds the secure token-issuing endpoint only. The admin page's file-picker/progress interface and post-upload media validation/transcoding pipeline are still required before operators can upload media through the dashboard. Do not publish an episode until its uploaded object has been verified in the correct bucket.


## Admin media upload interface

The protected admin forms now include a poster file picker and an episode video file picker. Poster uploads use a short-lived signed single-object URL and set the resulting public poster URL into the series form. Video uploads use the Supabase TUS resumable protocol with progress reporting and automatic retries; the resulting private object path is inserted into the episode form. The operator must still save the series/episode form after upload.

Deploy `admin-media-upload-url` and configure `VIDEO_BUCKET`, `POSTER_BUCKET`, `VIDEO_MAX_BYTES` (default 2 GiB) and `POSTER_MAX_BYTES` (default 10 MiB). The video bucket must remain private. The poster bucket must allow public reads for the current public-catalogue renderer. Configure Storage bucket-level file size limits to match or be stricter than the Edge Function limits. Browser MIME and size metadata are convenience checks, not content inspection; scan/transcode and verify media before publication.

The browser loads `tus-js-client` v4 from esm.sh at upload time for resumable transfers. This requires the deployed site to permit that module origin. Uploads require a saved series row so the server can scope object paths to its UUID. TUS signed uploads use the Storage direct hostname and the one-object `x-signature` token. Test large files, interrupted connections, CORS and mobile browsers in staging before production.


## Verify uploaded video before publishing

The `admin-catalogue` function now requires `VIDEO_BUCKET` and verifies that a published episode's private object exists in the configured bucket. It also requires the object key to be scoped under `series/<selected-series-uuid>/`. This prevents an episode from being published with a missing file or a path belonging to another series. Keep the video bucket private and set the same `VIDEO_BUCKET` secret on both `admin-catalogue` and `episode-playback-url`.


## Content protection and anti-copy layers

The web player now displays a rotating-per-playback session watermark (random session identifier plus playback timestamp), suppresses the browser context menu and drag action on the video, disables Picture-in-Picture/remote playback where supported, hides native download controls, and pauses playback when the page becomes hidden. These are deterrents and traceability aids, not DRM and not a guarantee against screenshots, screen recording, browser developer tools, or filming the display with another device.

Keep every episode video in the private `VIDEO_BUCKET`. Playback access is granted by the server only after publication and entitlement checks; signed playback URLs are temporary bearer credentials and should never be logged or shared. The browser should not expose original Storage object paths or permanent public video URLs.

For production rights protection, plan a multi-DRM streaming service and encrypted HLS/DASH packaging: Widevine for supported Android/Chromium environments, FairPlay for Apple platforms, and PlayReady where supported. DRM licensing must be server-authorized per user/session and integrated with the player SDK. Native Android should additionally use `FLAG_SECURE` on the playback Activity; this blocks many screenshots and non-secure displays but is not a universal guarantee. iOS capture detection can react to capture-state changes, but cannot guarantee prevention in every situation. Evaluate a commercial multi-DRM provider and test actual device/browser combinations before promising capture prevention to partners.


## Ad delivery and blocker detection

The player now has a conservative client-side ad-block notice. It checks whether a generic ad-slot probe is hidden by page-level filters and provides a retry/VIP route. A real ad integration must call `verifyAdDelivery(adElement)` for each actual ad creative/request and set its loaded state only after a successful response. A blocked probe or failed ad request is only a signal: DNS filtering, browser extensions, network outages, consent settings, and server errors can look alike.

Web pages cannot reliably identify which DNS resolver a visitor uses or prove that a DNS-level ad blocker is enabled. Do not fingerprint DNS providers, run hidden third-party beacon requests, or block playback based only on a failed probe. Before enforcement, retry the ad request and allow a limited fallback path. Never interrupt an episode mid-play; show a clear notice between episodes. VIP users should remain ad-free without being challenged. Respect consent and applicable privacy rules; do not collect or retain more diagnostic data than necessary.
