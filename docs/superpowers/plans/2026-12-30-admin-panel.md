# Admin Panel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** A panel from which the SuperAdmin controls everything in PigeonFly, and app dialogs for warnings, suspension, updates and maintenance.

**Architecture:** The server computes which dialogs a person must see (one pure function, unit tested) and the app only draws them, so rules can change without an app release. Suspension is enforced in the one global `AuthGuard`. The panel stays a client of `/v1/admin/*`.

**Tech Stack:** NestJS 10, Prisma 5, Redis, Next.js 14 (no UI library), Flutter 3.27. No new dependencies.

**Spec:** [docs/product/admin-panel.md](../../product/admin-panel.md)

## Global Constraints

- Keep the current colours and fonts of the panel and the app.
- Every app text in English, Urdu, Hindi and Arabic (`AppStrings._t`).
- Local `.env` points at the LIVE database. Test only on a throwaway local Postgres and Redis. No live write, `prisma db push` or `git push` without the lead's yes.
- Schema changes are additive. The live database is changed before the new backend is deployed, because the new Prisma client reads the new columns.
- Every admin write goes to `admin_actions`.
- Admin routes: `@Roles('superadmin')`.

## Review Focus

- A suspension that ends while the person is offline: they get in at once, without waiting for a job. (Task 1)
- A session cached before the suspension: refused on the very next request. (Task 1)
- Version text such as `1.0.10` against `1.0.9`, or `1.0`, or nonsense: compared by number, and nonsense never locks anyone out. (Task 1)
- An admin suspending themself or another SuperAdmin: refused. (Task 2)
- The status request failing (server asleep): the app opens as normal and does not show a false dialog. (Task 5)

## Phase 1: people, posts, app control

### Task 1: account state and app status (server)
**Files:** create `backend/src/shared/auth/suspension.ts`, `backend/src/modules/app-control/{app-control.module,app-config.service,app-status,app-control.controller,feature.guard}.ts`; modify `prisma/schema.prisma`, `shared/auth/{auth.guard,decorators}.ts`, `shared/errors/common-errors.ts`, `shared/socket/emit.service.ts`, `app.module.ts`, auth sign-in. Tests: `app-status.spec.ts`, `suspension.spec.ts`.
**Produces:** `suspendedNow({isSuspended, suspendedUntil}, now)`, `@AllowSuspended()`, `@Feature(name)`, `AppConfigService.get()/patch()`, `buildDialogs(input): Dialog[]`, `compareVersions(a, b): number | null`.
- [x] Tests for the order of dialogs, version comparison, expiry; see them fail; implement; see them pass.
- [x] Guard refuses with `403 account_suspended` and `details {until}`; the texts come with `me/status`.

### Task 2: admin users and posts (server)
**Files:** create `modules/moderation/{admin-users.service,admin-posts.service,admin-content.controller}.ts`; modify `moderation.service.ts`, `moderation.controller.ts`, post/tournament/record/discovery queries (`contentHidden`, hidden posts).
- [x] List with filters and totals, full detail, activity, notes, warn, notify, update, suspend, block, lift, sign out, delete, edit profile.
- [x] Posts: list with filters, pin, hide, show, delete.
- [x] End-to-end script on the throwaway database: each action, then what that person's own requests return.

### Task 3: panel shell and shared pieces (admin)
**Files:** modify `components/Shell.tsx`, `app/globals.css`; create `components/ui.tsx`, `components/ActionDialog.tsx`, `components/PhonePreview.tsx`.
- [x] Desktop, icon and phone layouts; nothing wider than the screen at 360, 768, 1024, 1440.

### Task 4: Users, user page, Posts, App control (admin)
**Files:** `app/users/page.tsx`, `app/users/[id]/page.tsx`, `app/posts/page.tsx`, `app/app-control/page.tsx`, `lib/{users,posts,appControl}.ts`.
- [x] Each button checked in a browser against the throwaway server.

### Task 5: dialogs in the app (mobile)
**Files:** create `lib/core/app_status/{app_dialog,app_status_service,app_status_gate}.dart`; modify `main.dart`, `api_client.dart`, `socket_service.dart`, `app_env.dart`, `app_strings.dart`, `pubspec.yaml` (1.1.0+2). Tests: `app_status_test.dart`.
- [x] Widget tests: warning needs "I understand"; suspended has no close; "Later" hides an optional update for this launch; failed request shows nothing; `AppEnv.appVersion` equals pubspec.

## Phase 2: tournaments (done 2026-12-30)
`flight_changes` table (who, old time, new time), full admin edit of any tournament including schedule before results exist, admin add/edit/delete of lofts and pigeons on any day, late and changed entries.

## Phase 3: safety (done 2026-12-30)
`safety_flags` and `safety_config`, word check in four languages on posts, tournaments and messages at send time (messages: refused, never shown to the admin), strike ladder, report buttons for users, tournaments and messages, Safety page.

## Phase 4: overview (done 2026-12-30)
Dashboard, Bots redesign (hourly activity), Flight records, Activity log, Notifications to many people.

## Phase 5: ads (own ads done 2026-12-30)
Own ads in the panel and the app (1.2.0). Not built: Google AdMob needs the lead's account and a store release.
