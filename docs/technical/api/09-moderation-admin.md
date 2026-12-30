[← API index](index.md) · schema [§9](../schema/09-moderation.md)

# Section 9: Moderation & Admin

User-facing report submit + the **SuperAdmin** web-panel endpoints. Admin routes require `@Roles('superadmin')` (JWT `role=superadmin`), offset pagination, and every write logs to `admin_actions`.

## User-facing
| Method · Path | Auth | Body → | Notes |
|---------------|------|--------|-------|
| `POST /v1/reports` | session | `{ target_type: post\|tournament\|user\|message\|record, target_id, reason: spam\|abuse\|inappropriate\|betting\|cheating\|other, note? }` → `201` | rate 20/h; Idempotency-Key |

## Safety (`/v1/admin/safety`, superadmin only) · ✅ implemented 2026-12-30
Reports from people and what the rules caught, as one queue of cases. A case id is `flag:<uuid>` or `report:<target_type>:<target_id>`; all open reports about one thing are one case.

| Method · Path | → | Notes |
|---------------|---|-------|
| `GET ?tab=waiting\|auto\|reported\|settled&offset=&limit=` | cases | each says which step comes next for that person (`next_step`) |
| `GET settings` · `PATCH settings` | settings | `catch_betting\|abuse\|illegal\|results\|devices\|flood`, `words[]` (3 to 40 letters, at most 200), `first_step\|second_step\|third_step` (`nothing\|warn\|suspend_1\|suspend_7\|suspend_30\|block`), `ask_before_block` |
| `POST {id}/{action}` | `200 { step, applied }` | `remove`: take it down, count a strike, do the next step (`applied: false` when that is a block and it must be asked first; send `{ block: true }`). `warn` · `block`: do just that. `ok`: nothing wrong, show it again. `undo`: put a changed landing back |

**What the rules do.** Post or tournament with a caught word: saved, but only its author sees it until the SuperAdmin decides. Message or name with a caught word: refused, `422 text_not_allowed`; the text of a message is never kept (AD14). Too many posts, tournaments or messages in a short time: `429`. A landing written or changed long after it happened, and more than 3 people on one phone: only put in the queue. Bots are never caught. Photos, and the names of lofts and pigeons, are not checked.

## Overview, records, log (`/v1/admin/*`, superadmin only) · ✅ implemented 2026-12-30
| Method · Path | → | Notes |
|---------------|---|-------|
| `GET overview` | dashboard | people, tournaments and posts apart from bots; new people for 14 days (Pakistan time); what needs a decision |
| `GET log?kind=all\|people\|content\|settings&offset=&limit=` | list | every write in the panel, newest first; read only |
| `GET records?filter=live\|finished\|people\|bots&q=&offset=&limit=` | list | private records are only counted, `meta.private_count` (AD8) |
| `POST records/{id}/end` · `DELETE records/{id}` | `204` | end a live record; soft delete |

## Message to many (`/v1/admin/broadcasts`, superadmin only) · ✅ implemented 2026-12-30
| Method · Path | → | Notes |
|---------------|---|-------|
| `GET` · `GET countries` | lists | sent and planned ones; countries people come from |
| `POST reach` | how many people, and how many of them by push | `{ audience }` |
| `POST` | `201 { id }` | `{ kind: notification\|message\|update, title?, body?, strict?, audience: { who: everyone\|country\|platform\|inactive, value? }, opens: { type: tournament\|post\|link, value } \| null, send_at? }` |
| `POST try` | `204` | the same plus `username`: only that person gets it, now |
| `POST {id}/cancel` | `204` | only before it is sent |

Sent by the scheduler process, which looks every 10 seconds. It goes on after a restart and nobody gets it twice. A link arrives as `link_url` in the notification's data and opens in the browser (app 1.2.0 and newer).

## Ads (superadmin only, but the first two) · ✅ implemented 2026-12-30
The SuperAdmin's own ads; no ad network. The app gets them in `app/me/status` (see [§12](12-app-control.md)).

| Method · Path | → | Notes |
|---------------|---|-------|
| `POST /v1/ads/{id}/view` · `click` | `204` | anyone signed in; each person counts at most once an hour |
| `GET /v1/admin/ads` | `{ settings, ads[] }` | with `view_count` and `click_count` |
| `PATCH /v1/admin/ads/settings` | `204` | `enabled, between_posts, posts_gap (3 to 50), tournament_list, tournament_page, full_screen, full_screen_per_day (1 to 10), app_open`, and `google { on, test, units { banner, native, interstitial, rewarded, rewarded_interstitial, app_open: { id, on } }, every_screens (3 to 50), minutes_between, reward_minutes, app_open_hours, banner_off[] }`. Everything is optional and the rest stays, also inside `google`. `409` when two kinds have the same id |
| `POST /v1/admin/ads` · `PATCH {id}` | `201 { id }` · `204` | the whole ad: `{ title, body?, image_url?, link_url? (https only), button_text?, active, starts_at?, ends_at? }` |
| `DELETE /v1/admin/ads/{id}` | `204` | soft |

## Tournaments (`/v1/admin/tournaments`, superadmin only) · ✅ implemented 2026-12-30
Any tournament, whoever runs it, even when its organizer is hidden. Every write is logged in `admin_actions`, refreshes the standings and sends `tournament.update`. Times are `HH:MM` on the organizer's clock.

| Method · Path | → | Notes |
|---------------|---|-------|
| `GET ?filter=all\|people\|bots\|running\|coming\|finished\|deleted&q=&organizer=&offset=&limit=` | list | `q` matches the name or the organizer; featured first |
| `GET {id}` | tournament | with days, lofts (`loft_number`, totals per day), `late`, `changes` (made by the organizer, not yet put back), `history` (newest 80: `{type, at, text, loft_day}`; type `home` is one loft's whole day, with `loft_day` = name, photo_url, is_removed, day_number, total_seconds and its pigeons, first home first). Counts no view |
| `GET {id}/days/{dayId}` | landings | `written_at`, `minutes_late` (0 up to an hour, and for bots), `changed_from`, `by_admin` |
| `PATCH {id}` | `204` | any field of the create form. After the first landing: `start_date` and `schedule_type` are refused; `num_days` may not drop a day with landings; `fly_time` counts every flight again and may not pass a landing; `pigeon_count` may not go below what a loft already has. All `422` |
| `POST {id}/actions/{end\|reopen\|feature\|unfeature\|delete\|restore}` | `204` | ended → the organizer gets `409 tournament_ended` on a new landing. Featured → first in every list of the app |
| `DELETE {id}` | `204` | the same as `actions/delete`; soft |
| `POST {id}/participants` · `PATCH` · `DELETE {id}/participants/{pid}` | `201 { id }` · `204` | also after the start; removing one ranks the rest again |
| `POST {id}/participants/{pid}/flights` | `201 { id }` | `{ day_id, pigeon_name, time }`, any day that has begun |
| `PATCH` · `DELETE {id}/participants/{pid}/flights/{fid}` | `204` | `{ pigeon_name?, time? }` |
| `POST {id}/changes/{cid}/undo` | `204` | puts a landing the organizer changed or deleted back as it was |

## People and posts (`/v1/admin/*`, superadmin only) · ✅ implemented 2026-12-30
Lists return `meta: { offset, limit, total, counts }`, `counts` being the number per filter for the same search. Actions on a SuperAdmin account → `403 forbidden`.

| Method · Path | → | Notes |
|---------------|---|-------|
| `GET users?filter=people\|bots\|suspended\|all&q=&offset=&limit=` | list | `q` matches name, username, email. `state`: `active` \| `suspended` (has an end) \| `blocked` |
| `GET users/{id}` | user | with devices, counts, reports against them, notices, suspensions, notes |
| `GET users/{id}/activity?kind=all\|tournaments\|posts\|records\|social` | events | newest 100; private records are left out (AD8). Each has what it is about in full, as in the lists: `post`, `tournament`, `person` or `record` (with its pigeons), else null; deleted ones are marked `is_deleted` |
| `PATCH users/{id}` | `204` | `{ display_name, username, bio, city, photo_url }`, any of them |
| `POST users/{id}/warn` | `201 { id }` | `{ title?, body, reason?, push=true }` → dialog closed only by "I understand" |
| `POST users/{id}/message` | `201 { id }` | `{ title?, body, push=false }` → dialog with "OK" |
| `POST users/{id}/ask-update` | `201 { id }` | `{ title?, body?, strict=false }` → replaces the open one |
| `DELETE users/{id}/notices/{nid}` | `204` | take back one they have not closed |
| `POST users/{id}/notify` | `204` | `{ title, body, entity_type?, entity_id? }` → notification only (`admin_message`) |
| `POST users/{id}/suspend` | `204` | `{ title?, message?, suspended_until?, hide_content? }`; no end = block, which always hides their content |
| `POST users/{id}/unsuspend` | `204` | lift, and show their content again |
| `POST users/{id}/sign-out` | `204` | every token issued until now stops working |
| `DELETE users/{id}` | `204` | `{ username }` must match, else `409`; soft (G9) |
| `POST users/{id}/notes` · `DELETE users/{id}/notes/{nid}` | note · `204` | only admins see them |
| `GET posts?filter=all\|people\|bots\|reported\|hidden&q=&author=&offset=&limit=` | list | posts of deleted people are left out |
| `POST posts/{id}/{pin\|unpin\|hide\|show\|remove}` | `204` | hide and remove also close its open reports |

**Suspension** is checked on every request (`AuthGuard`): `403 account_suspended`, `details.until` (null = blocked). Routes marked `@AllowSuspended()` still answer: `app/me/status`, notice ack, `auth/session/current`, `auth/device`. It ends by itself at `suspended_until`; the scheduler process brings the content back within a minute.

**Touches:** socket `app.status` (their dialogs changed). Queue `push-send` (moderation notices → "PigeonFly Team"). `SuspensionSweeper` (every minute, scheduler process) lifts ended suspensions.

> The admin **UI** (Next.js) is a separate surface (`admin/` — own AGENTS.md + docs later); it consumes only these endpoints, never the DB.
