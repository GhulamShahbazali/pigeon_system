[← API index](index.md) · schema [§9](../schema/09-moderation.md) · product [admin-panel.md](../../product/admin-panel.md)

# Section 12: App control

What the app must show in front of a person, and the switches behind it. ✅ implemented 2026-12-30.

| Method · Path | Auth | → | Notes |
|---|---|---|---|
| `GET /v1/app/status?platform=android\|ios&version=1.1.0` | public | status | maintenance and update only |
| `GET /v1/app/me/status?platform=&version=` | session, also suspended | status | all dialogs |
| `POST /v1/app/notices/{id}/ack` | session, also suspended | `204` | closed by its owner; a strict update cannot be closed; `404` for someone else's |
| `GET /v1/admin/app-config` | superadmin | config + `versions[]` | how many phones have each version |
| `PATCH /v1/admin/app-config` | superadmin | config | any of the fields; `422` when the oldest allowed is newer than the newest, or an update is forced without a newest version |

**Status:** `{ dialogs[], notice, support_whatsapp, privacy_url, terms_url, features{posting, chat, tournaments, go_live, signups} }`. `app/me/status` also has `ads`: `{ posts_gap, tournament_list, tournament_page, full_screen_per_day, app_open, items[{ id, title, body, image_url, link_url, button_text }] }`, everything 0 or false when no ad is running; visitors see no ads. `ads.google` is null when Google ads are off, else `{ test, units { kind: id or null when that kind is off }, posts_gap, tournament_list, every_screens, minutes_between, reward_minutes, app_open_hours, banner_off[] }` (an id is `""` in test mode when none was added)

**Dialog:** `{ type: maintenance|suspended|blocked|update|warning|message, id, title, message, dismissible, until, url }`. Shown one at a time, in the order given. `title`/`message` null = the app writes it in the person's language. `id` set = report closing it with `ack`.

**Features off:** `403 feature_off`, `details.feature`, on `POST posts`, `POST messages`, `POST tournaments`, `POST records/{id}/go-live`, `POST me/records` with `privacy=live`, `POST auth/complete-signup`. SuperAdmin and bots are not held back.

**Socket:** `app.status` (empty payload) → ask for the status again. To one person after an action on them, to everybody after a config or ads change. The config is cached for 10 s in each process.
