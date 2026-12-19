# VizoraMax Short — engagement analytics migration

This migration adds the first database layer for episode views, active viewers, and the series ranking periods.

## What it adds

- `episode_view_sessions`: one live playback session per episode, with a heartbeat timestamp.
- `episode_view_events`: a qualified view event after a session has remained active for at least 30 seconds. A session contributes at most one event per episode per UTC day.
- `heartbeat_episode_view(episode_id, session_id)`: update the playback heartbeat and return the series total view count, active viewer count, and whether this session qualified.
- `get_series_engagement(series_id)`: read aggregate counts for a published series.
- `get_series_ranking(period_days, result_limit)`: rank published series for 1, 7, 20, 30, or 0 days (all time).
- `cleanup_stale_episode_view_sessions()`: remove expired session rows. This is intentionally not executable by browser roles.

## Important security and launch notes

1. This migration is **not deployed** by committing it to GitHub. It must be reviewed and applied to the correct Supabase project.
2. Before production, route heartbeat calls through a Supabase Edge Function. Add per-IP/device rate limits, bot filtering, request validation, and monitoring. A client-provided UUID is a session identifier, not proof of a human viewer; direct RPC access alone is not fraud-proof.
3. The browser must create a random UUID for each playback session and send a heartbeat about every 30 seconds while the episode is actually playing. Stop heartbeats when playback ends or the page is backgrounded. The active count uses a 90-second freshness window.
4. A qualified view is recorded after 30 seconds. Repeated sessions from the same identifier are de-duplicated per episode per UTC day.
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
- Connect the frontend player to heartbeat and engagement reads.
- Connect the ranking screen to `get_series_ranking`.
- Add automated tests for unpublished content, repeated sessions, period boundaries, and stale-session cleanup.
- Verify the queries with realistic traffic before presenting counts as live public metrics.
