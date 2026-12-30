[← API index](index.md) · design [bots/index.md](../bots/index.md) · schema §1 (`is_bot`) + `bot_config`

# Section 11: Bots / Liveness (admin)

SuperAdmin-only controls for the content-seeding bot engine (see [bots/index.md](../bots/index.md)). The engine runs in the **scheduler** process and reads `bot_config` + Redis live; the API only reads/writes those, so toggling here takes effect within one tick — no redeploy. Every change is in the activity log.

All routes `@Roles('superadmin')`, prefixed `/v1/admin/bots`.

| Method · Path | Body → Response | Notes |
|---------------|-----------------|-------|
| `GET /overview` | → `{ enabled, active_source, total_bots, awake_now, today:{posts,likes,views,follows,tournaments,records}, live_records_now, hours[], now_hour, hours_so_far, worked_hours, per_day }` | dashboard header. `today.records` = live records created today; `live_records_now` = bot records currently live. `hours[]` is today hour by hour in Pakistan time; an hour without any activity means the server was asleep |
| `GET /config` | → `{ data: BotConfig }` | the live knobs |
| `PATCH /config` | partial `BotConfig` → `{ data }` | kill-switch (`enabled`), rates, cooldowns, caps — editable live |
| `GET /roster` | `?q=&offset=&limit=` → `{ data:[bot], meta }` | bot list + `awake_now` per row |
| `GET /active-source` · `POST /active-source` | `{ source: 'schedule'|'manual' }` → `204` | Schedule (UTC windows) vs Manual (picked set) |
| `GET /manual-selection` · `POST /manual-selection` | `{ ids: uuid[] }` → `204` | the Manual-mode awake set |
| `GET /content` | → `{ data: pools }` | caption/image/tournament pool sizes (Photos and text tab), the photos themselves by kind (`photos{desi,racing,medicine}`), `racingShare` and `captionList`. Pigeon photos are 95% desi (the product's main breed) and 5% racing; medicine posts have their own pool |

**`BotConfig`:** `enabled, tickIntervalSec, gapWindowSec, postsPerMin, botPostCooldownMin, likesPerMin, newestBiasPct, maxBotLikesPerPost, viewsPerMin, viewBatchSize, followsPerMin, tournamentsPerDay, recordsPerDay`. (`postsPerMin` default `1` ≈ one post every 1–2 min — a calm, readable feed; admin-tunable.)

**Gradual pacing (realism):** bot content evolves over real time instead of appearing fully-formed:
- **Live records** go live with at most one early bird; the remaining pigeons land one at a time (`doLiveRecordTick`, ~2 landings/min across all live bot records) so watchers see the count tick up.
- **Tournaments** are announced 3 days to 2 weeks ahead. Participants join one by one until midnight before the start (T3b). On a flying day pigeons land one at a time, only after the fly time; at the end of the day every participant has data, with a random few pigeons missing.

**Touches:** `bot_config` table; Redis `bots:*` (active_source, manual_selection, cooldowns, rate caps, daily tournament counter). No sockets. Bots act through the real feed/social/tournament/record use-cases, so their activity raises the same `content_like` / `new_follower` / `participant_added` / `tournament_day_results` notifications + counters as real users.
