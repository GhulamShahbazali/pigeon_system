# Admin panel: what it contains

> Agreed with the lead on 2026-12-30 (designs shown and accepted). Decisions: [locked-decisions.md §6](locked-decisions.md).
> Build order: [the plan](../superpowers/plans/2026-12-30-admin-panel.md).

Works on desktop, tablet (icon menu) and phone (bottom bar: Home, Users, Tournaments, Bots, More). Keeps the panel's current colours and font.

| Section | What the SuperAdmin does there | Phase |
|---|---|---|
| Users | Search and filter people and bots; open one person in full; warn, notify, ask to update, sign out, suspend, block, delete; private notes | 1 |
| Posts | Every post, by anyone; pin, hide, show again, delete; the same list inside a user's page | 1 |
| App control | Versions, update dialog, maintenance screen, features on/off, support and legal links, notice on Home | 1 |
| Tournaments | Open any tournament; edit everything; add, edit, remove lofts and pigeons; see late and changed entries and who made them | 2 |
| Safety | Reports, plus posts and tournaments caught automatically; words that are never allowed; what happens the 1st, 2nd and 3rd time | 3 |
| Dashboard, Bots, Flight records, Activity log, Notifications | Overview, the redesigned bots page, records, who changed what, message to everyone | 4 |
| Ads | Own ads and Google ads (AdMob): ids, where and how often | 5 |

## What a person sees in the app

The server decides; the app only draws. `GET /v1/app/me/status` returns the dialogs to show, in this order. One at a time.

| Dialog | When | Can they close it? |
|---|---|---|
| Maintenance | Maintenance mode is on | No, "Try again" |
| Suspended / blocked | The account is suspended (until a time) or blocked (no end) | No, only "Contact support" and "Sign out" |
| Must update | Their version is older than the oldest allowed and Force is on, or the admin asked this person strictly | No, "Update now" |
| Warning | The admin warned them and they have not tapped "I understand" | Only with "I understand"; the time is saved |
| Message | The admin sent a message as a dialog | "OK" |
| Can update | A newer version exists and Suggest is on, or the admin asked this person | "Update now" or "Later" |

- A title or text the admin leaves empty is shown in the person's own language (English, Urdu, Hindi, Arabic).
- Apps from before 1.1.0 do not know these dialogs. A suspended or blocked person is still refused by the server there.
- A dialog appears within seconds if the app is open (socket `app.status`), otherwise when the app is next opened or brought back.

## Ads

- Two sources: the SuperAdmin's own ads (app 1.2.0 and newer) and Google AdMob (Android app 1.3.0 and newer). Only for people who are signed in.
- "Ads are on" is the one switch for everything. Google ads have a second one, and each of the six kinds its own. All ads are off until turned on.
- Between posts and in the tournament list an own ad comes first; Google fills the places while none is running.
- An own full screen ad shows when someone leaves a tournament, at most as often a day as set, and can be closed at once. Warnings and update dialogs come before it.
- Every own ad says "Ad" in the person's language.

### Google ads

The page starts with "Which ad on which screen", written from the settings as they are now.

| Kind | Where | Off when |
|---|---|---|
| Banner | Under every screen without the bottom menu; each screen has a switch. Hidden while the keyboard is open. Off by default for chat and the "new post / tournament / record" forms (Google forbids banners beside a text box) | |
| Native advanced | Between posts (after every 8), tournament list (after every 5). A list with 3 or more, but fewer than that, has one at its end | an own ad is running |
| Interstitial | Going back to a screen, after a number of opened screens (6) and minutes (3) | the screen they return to is a chat or a form |
| Rewarded interstitial | Takes turns with the interstitial; asks first with a 5 second countdown and "No thanks" | same |
| Rewarded | In the app's settings, only when they tap it | |
| App open | On the splash screen (waits 5 seconds at most) and coming back after 30 seconds, once in 4 hours, also over a restart. Not on the very first start. With Test ads on: every start | an own ad shows at the start |

- In the app every screen is opened by the router or a `ScreenRoute`, never a `MaterialPageRoute`: without a name it has no banner.
- The reward is time without any ads (30 minutes), own ads included. It is kept over a restart.
- **Test ads** shows Google's sample ads to everyone. It is on until turned off; debug builds always use sample ads.
- The AdMob **app** id is part of the app (`AndroidManifest.xml`), Google does not allow changing it from outside. The six **ad unit** ids come from the panel.
- Consent (EU, UK): the app shows the message made in AdMob under Privacy & messaging. Without one, ads are not personalized.
- iOS shows no Google ads until it has an app id of its own.

## Limits agreed

- Private chats are never shown to the admin. A reported message is shown alone.
- Private flight records are counted, not shown, until AD8 is decided.
- A SuperAdmin account cannot be warned, suspended, blocked or deleted from the panel.
- The rules read text only. Photos, and the names of lofts and pigeons, are not checked.
- Deleting is soft (G9): the person and their content disappear, the rows stay.
