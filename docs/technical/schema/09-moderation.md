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
| `reason` | enum | Yes | `spam` \| `abuse` \| `inappropriate` \| `betting` \| `cheating` \| `other` |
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

## Table: `safety_config`
One row (`id = 1`): `catch_betting|abuse|illegal|results|devices|flood`, `words[]`, `first_step`, `second_step`, `third_step` (`nothing|warn|suspend_1|suspend_7|suspend_30|block`), `ask_before_block`. How often a person was found guilty is `users.strikes`.

## Table: `safety_flags`
What the rules caught by themselves. Never holds the text of a private message.
| Column | Type | Req | Notes |
|--------|------|-----|-------|
| `id` | UUID | Yes | PK |
| `kind` | enum | Yes | `betting` \| `abuse` \| `illegal` \| `word` \| `result` \| `devices` \| `flood` |
| `target_type`, `target_id` | enum, UUID | Yes | as in `reports` |
| `user_id` | UUID | Yes | who did it |
| `text`, `data` | text, json | No | the caught text, and what the panel needs to explain it |
| `count` | int | Yes | again while still open only counts up |
| `status` | enum | Yes | as in `reports` |
| `created_at`, `updated_at`, `settled_at` | timestamp | | |

**Indexes:** `(status, created_at)`; `(target_type, target_id)`; `(user_id)`.

## Table: `broadcasts`
A message to many: `kind` (`notification|message|update`), `title`, `body`, `strict`, `audience` (json), `entity_type` + `entity_id` or `link_url` (what it opens), `send_at`, `started_at`, `sent_at`, `cancelled_at`, `recipients`, `admin_id`. **Index:** `(send_at)`.

## Table: `ads_config`
One row (`id = 1`): `enabled` (off at first), `between_posts` + `posts_gap`, `tournament_list`, `tournament_page`, `full_screen` + `full_screen_per_day`, `app_open`, `google` (json: AdMob ids and switches, defaults in `modules/ads/google-ads.ts`).

## Table: `ads`
`title`, `body`, `image_url`, `link_url`, `button_text`, `active`, `starts_at`, `ends_at`, `view_count`, `click_count`, `deleted_at` (soft).

## Table: `admin_actions`
Audit log of every SuperAdmin write (hide/remove/block/edit/delete).
| Column | Type | Req | Notes |
|--------|------|-----|-------|
| `id` | UUID | Yes | PK |
| `admin_id` | UUID | No | FK `users` — SET NULL |
| `action` | enum | Yes | `hide` \| `remove` \| `block` \| `unblock` \| `edit` \| `delete` \| `suspend` \| `unsuspend` \| `warn` \| `notify` \| `ask_update` \| `sign_out` \| `pin` \| `unpin` \| `show` \| `settings` \| `add` \| `restore` \| `feature` \| `unfeature` \| `end` \| `reopen` \| `settle` \| `broadcast` |
| `target_type` | text | Yes | `post`, `tournament`, `record`, `user`, `message`, `app`, `bots`, `safety`, `broadcast`, `ads`, `ad` … |
| `target_id` | text | Yes | |
| `note` | text | No | |
| `created_at` | timestamp | Yes | |

**Indexes:** `(admin_id, created_at DESC)`; `(target_type, target_id)`.

---

*Section 9: Moderation · v0.3 · 2026-12-30*
