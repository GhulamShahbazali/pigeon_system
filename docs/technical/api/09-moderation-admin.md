[← API index](index.md) · schema [§9](../schema/09-moderation.md)

# Section 9: Moderation & Admin

User-facing report submit + the **SuperAdmin** web-panel endpoints. Admin routes require `@Roles('superadmin')` (JWT `role=superadmin`), offset pagination, and every write logs to `admin_actions`.

## User-facing
| Method · Path | Auth | Body → | Notes |
|---------------|------|--------|-------|
| `POST /v1/reports` | session | `{ target_type, target_id, reason, note? }` → `201` | rate 20/h; Idempotency-Key |

## Admin (`/v1/admin/*`, superadmin only)
| Method · Path | → | Notes |
|---------------|---|-------|
| `GET /v1/admin/reports?status=&offset=&limit=` | `{ data, meta:{total} }` | review queue |
| `POST /v1/admin/reports/{id}/action` | `204` | `{ action: dismiss\|hide\|remove\|block, note? }` → logs `admin_actions` |
| `GET /v1/admin/tournaments` | `{ data, meta }` | browse all |
| `DELETE /v1/admin/tournaments/{id}` | `204` | ✅ **implemented** — SuperAdmin soft-delete any tournament (T5); sets `deleted_at`, logs `admin_actions` (`remove`). 404 if already gone |
| `PATCH /v1/admin/tournaments/{id}` | `{ data: tournament }` | ✅ **implemented** — SuperAdmin edit of the cosmetic/contact fields only (`title`, `description`, `rules`, `cover_url`, `organizer_contact`) per **T15**; schedule-defining fields are locked. logs `admin_actions` (`edit`). 404 if gone |
| `POST /v1/admin/tournaments` | — | admin create-on-behalf (pending — use `POST /v1/tournaments`, organizer = caller, for now) |

## People and posts (`/v1/admin/*`, superadmin only) · ✅ implemented 2026-12-30
Lists return `meta: { offset, limit, total, counts }`, `counts` being the number per filter for the same search. Actions on a SuperAdmin account → `403 forbidden`.

| Method · Path | → | Notes |
|---------------|---|-------|
| `GET users?filter=people\|bots\|suspended\|all&q=&offset=&limit=` | list | `q` matches name, username, email. `state`: `active` \| `suspended` (has an end) \| `blocked` |
| `GET users/{id}` | user | with devices, counts, reports against them, notices, suspensions, notes |
| `GET users/{id}/activity?kind=all\|tournaments\|posts\|records\|social` | events | newest 100; private records are left out (AD8) |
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
