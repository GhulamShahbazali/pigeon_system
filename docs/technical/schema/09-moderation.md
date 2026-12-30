[← Back to schema index](index.md)

---

# Section 9: Moderation

> User reports + SuperAdmin actions (from the web admin panel). Kept for audit until the user is permanently deleted; moderator FKs `SET NULL`.
> Admin authority: `../../product/locked-decisions.md` §6 (AD1–AD9).

## Table: `reports`
| Column | Type | Required | Notes |
|--------|------|----------|-------|
| `id` | UUID | Yes | PK |
| `reporter_id` | UUID | No | FK `users` — **SET NULL** on reporter delete |
| `target_type` | enum | Yes | `post` \| `tournament` \| `user` \| `message` \| `record` |
| `target_id` | UUID | Yes | polymorphic |
| `reason` | enum | Yes | `spam` \| `abuse` \| `inappropriate` \| `other` |
| `note` | text | No | |
| `status` | enum | Yes | `open` \| `reviewed` \| `actioned` \| `dismissed` — default `open` |
| `created_at` | timestamp | Yes | |

**Indexes:** `(status, created_at DESC)` — admin queue; `(target_type, target_id)`; rate-limited (`rate_limit:reports`).

## Table: `user_suspensions`
| Column | Type | Req | Notes |
|--------|------|-----|-------|
| `id` | UUID | Yes | PK |
| `user_id` | UUID | Yes | FK `users` (cascade on permanent delete) |
| `moderator_id` | UUID | No | FK `users` — SET NULL |
| `title` | text | No | shown to the person; null = the app's own words |
| `reason` | text | No | the message shown to the person |
| `suspended_until` | timestamp | No | null = indefinite (block) |
| `lifted_at` | timestamp | No | |
| `created_at` | timestamp | Yes | |

Setting a suspension updates `users.is_suspended`, `users.suspended_until` and `users.content_hidden`. The guard stops refusing at `suspended_until`; the scheduler then lifts it.

## Table: `user_notices`
Dialogs for one person: warning, message, or a request to update.
| Column | Type | Req | Notes |
|--------|------|-----|-------|
| `id` | UUID | Yes | PK |
| `user_id` | UUID | Yes | FK `users` (cascade) |
| `admin_id` | UUID | No | who sent it |
| `kind` | enum | Yes | `warning` \| `message` \| `update` |
| `title`, `body` | text | No | null = the app's own words |
| `reason` | text | No | only admins see it |
| `strict` | boolean | Yes | `update` only: cannot be closed |
| `created_at` | timestamp | Yes | |
| `acked_at` | timestamp | No | when they closed it |
| `cancelled_at` | timestamp | No | taken back by the admin |

**Indexes:** `(user_id, created_at)`.

## Table: `admin_notes`
Private notes about a person: `id`, `user_id` (cascade), `admin_id`, `text`, `created_at`.

## Table: `app_config`
One row (`id = 1`): newest and oldest allowed version and store link per platform, `suggest_update`, `force_update`, `update_message`, `maintenance` + message, `notice_on` + text, `support_whatsapp`, `privacy_url`, `terms_url`, `allow_posting\|chat\|tournaments\|go_live\|signups`.

## Table: `admin_actions`
Audit log of every SuperAdmin write (hide/remove/block/edit/delete).
| Column | Type | Req | Notes |
|--------|------|-----|-------|
| `id` | UUID | Yes | PK |
| `admin_id` | UUID | No | FK `users` — SET NULL |
| `action` | enum | Yes | `hide` \| `remove` \| `block` \| `unblock` \| `edit` \| `delete` \| `suspend` \| `unsuspend` \| `warn` \| `notify` \| `ask_update` \| `sign_out` \| `pin` \| `unpin` \| `show` \| `settings` |
| `target_type` | enum | Yes | `post` \| `tournament` \| `record` \| `user` \| `report` |
| `target_id` | UUID | Yes | |
| `note` | text | No | |
| `created_at` | timestamp | Yes | |

**Indexes:** `(admin_id, created_at DESC)`; `(target_type, target_id)`.

---

*Section 9: Moderation · v0.2 · 2026-12-30*
