# VizoraMax Short — Mux playback integration

This branch contains the first Mux playback integration layer. It is intentionally not deployed to Supabase or the live site.

## What is prepared

- `episodes.mux_asset_id` and `episodes.mux_playback_id` optional metadata columns (migration file only).
- `get-playback-url` signs Mux playback JWTs server-side and returns an HLS URL.
- Existing private Supabase Storage playback remains available for episodes without a Mux playback ID.
- The player loads HLS.js 1.7.5 and uses it for HLS playback in browsers such as Chrome on Android.

## Required Supabase Edge Function secrets

Add these to the Supabase project's Edge Function Secrets. Do not put them in GitHub, frontend JavaScript, or chat messages.

- `MUX_SIGNING_KEY_ID`: the key ID returned by Mux when a signing key is created.
- `MUX_SIGNING_PRIVATE_KEY`: the private key returned by Mux, preferably preserved in its original base64-encoded PEM form. The function also accepts a PEM string.

The function reads these values only on the server. They are not returned to the browser.

## Activation sequence — not yet performed

1. Reconcile the existing Supabase migration history before applying the new migration. Do not run `supabase db push` until that reconciliation is complete.
2. Create a Mux signing key in the correct Mux environment and store its two values in Supabase Edge Function Secrets.
3. Review and explicitly approve deployment of the updated `get-playback-url` Edge Function.
4. Apply the metadata migration only after migration history is reconciled.
5. Associate a real, approved episode with its Mux asset ID and signed playback ID, then test authenticated playback on Android and desktop.

## Important boundaries

- The existing Mux test asset is infrastructure-only and is not inserted into the public catalog.
- This change does not yet move creator video uploads from Supabase Storage to Mux.
- No Edge Function deployment, database migration, PR merge, or live-site deployment is performed by this branch change.
