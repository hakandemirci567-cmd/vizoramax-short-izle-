# VizoraMax Short — backend foundation

This repository's GitHub Pages site is a static frontend. This folder defines the first secure backend layer for a real membership, catalog and VIP platform.

## Fixed product rules

- Free account registration is free.
- Free members watch episodes with advertising inserted between episodes.
- VIP members watch without ads.
- VIP monthly: **599 TL**.
- VIP yearly: **5.990 TL**.
- No coins, tokens, or per-episode purchases.

## Proposed backend

Supabase is the selected implementation target for this foundation:
- Auth for email verification, password reset and sessions.
- PostgreSQL with Row Level Security (RLS) for profiles, catalog, subscriptions, favorites and watch history.
- Private Storage buckets for video and poster assets.
- Edge Functions for checkout creation, signed playback access, ad selection and payment webhooks.

The SQL migration is in `supabase/migrations/202612170001_initial_schema.sql`.

## Apply the database foundation

1. Create a Supabase project in an account controlled by the platform owner.
2. Open SQL Editor.
3. Run the migration file in full.
4. In Authentication settings, configure the production site URL and email templates/SMTP before public registration.
5. Create private Storage buckets for episode video and protected media. Do not make full-episode files public.
6. Create the first administrator only through a trusted server-side process after verifying the owner's identity. Never allow a browser to assign itself the admin role.

## Critical security and payment rules

- Never place the Supabase service-role key, payment API secret, webhook secret or storage signing secret in `index.html` or any browser bundle.
- Do not trust a browser redirect or a client-side “payment successful” message to grant VIP.
- Checkout must be created server-side. VIP is activated only after the payment provider's signed webhook is verified and deduplicated using `payment_events(provider, provider_event_id)`.
- Use a Turkish payment provider account approved for the actual business and verify its current recurring-payment/subscription support before implementation. Provider onboarding, KYC and merchant approval are owner actions.
- The browser must not be allowed to write `subscriptions`, `payment_events`, `user_roles` or trusted playback events.
- A free user's ad decision must be made by the server from the authenticated subscription state. Insert ads between episodes, never by changing the agreed policy to mid-episode ads.
- VIP playback must use a server-authorized signed URL or token with a short expiry. Keep video objects private.
- Configure rate limits, abuse monitoring, backups, MFA for administrators, and least-privilege access before launch.

## Still required before production

This is a database/security foundation, not a live payment or video service. The following require account setup and provider-specific implementation:
- Supabase project URL and public anon key (the anon key is designed for browser use when RLS is correctly configured).
- Auth email/SMTP configuration and production redirect URLs.
- Approved Turkish payment merchant account and webhook credentials.
- Private video storage/CDN and transcoding/streaming setup.
- Edge Functions for checkout, signed playback, inter-episode ad decisioning, and verified payment webhook.
- Legal pages, privacy/cookie notices, distance-sales/subscription terms where applicable, and operational compliance review.

## Important note about the first migration

The SQL establishes RLS-protected tables and intentionally does not expose privileged write operations to browser clients. It does not create an administrator automatically and does not activate VIP by itself. Review and test policies in a staging project before production.
