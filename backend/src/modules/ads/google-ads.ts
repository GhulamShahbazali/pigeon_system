import { z } from 'zod';

/** The kinds of AdMob ad the app can show; each has its own ad unit. */
export const UNIT_KINDS = ['banner', 'native', 'interstitial', 'rewarded', 'rewarded_interstitial', 'app_open'] as const;
export type UnitKind = (typeof UNIT_KINDS)[number];

/** Screens of the app without the bottom menu: a banner fits there. */
export const BANNER_SCREENS = [
  'tournament', 'winner', 'my_tournaments', 'post', 'live_record', 'profile', 'notifications', 'inbox', 'requests',
  'search', 'find_friends', 'settings', 'edit_profile', 'language', 'notification_settings',
  'chat', 'create_tournament', 'create_post', 'add_record',
] as const;

/** Google forbids banners next to a text box or a button people keep tapping. */
const NO_BANNER = ['chat', 'create_tournament', 'create_post', 'add_record'] as const;

const unitId = z
  .string()
  .trim()
  .refine((v) => !v.includes('~'), 'is the app ID. An ad unit ID has a / in it')
  .refine((v) => !v || /^ca-app-pub-\d{16}\/\d{10}$/.test(v), 'does not look like ca-app-pub-0000000000000000/0000000000');

const unit = z.object({ id: unitId, on: z.boolean() });
const fields = {
  on: z.boolean(),
  /** Google's sample ads instead of real ones, for trying things out. */
  test: z.boolean(),
  /** Google allows one ad over the screen after every two actions at most. */
  every_screens: z.number().int().min(3).max(50),
  minutes_between: z.number().int().min(1).max(120),
  reward_minutes: z.number().int().min(5).max(1440),
  app_open_hours: z.number().int().min(1).max(48),
  banner_off: z.array(z.enum(BANNER_SCREENS)).transform((v) => [...new Set(v)]),
};

const perKind = <T extends z.ZodTypeAny>(make: () => T) =>
  Object.fromEntries(UNIT_KINDS.map((k) => [k, make()])) as Record<UnitKind, T>;

/** What is stored; whatever was never set gets its default. */
const Stored = z.object({
  on: fields.on.default(false),
  test: fields.test.default(true),
  every_screens: fields.every_screens.default(6),
  minutes_between: fields.minutes_between.default(3),
  reward_minutes: fields.reward_minutes.default(30),
  app_open_hours: fields.app_open_hours.default(4),
  banner_off: fields.banner_off.default([...NO_BANNER]),
  units: z.object(perKind(() => unit.default({ id: '', on: true }))).default({}),
});
export type GoogleAds = z.infer<typeof Stored>;

export const GoogleAdsPatch = z
  .object({ ...fields, units: z.object(perKind(() => unit.partial().strict())).partial().strict() })
  .partial()
  .strict();
export type GoogleAdsPatch = z.infer<typeof GoogleAdsPatch>;

export const readGoogleAds = (stored: unknown): GoogleAds => Stored.parse(stored ?? {});

export function mergeGoogleAds(now: GoogleAds, { units, ...patch }: GoogleAdsPatch): GoogleAds {
  const next = { ...now, ...patch, units: { ...now.units } };
  for (const kind of UNIT_KINDS) next.units[kind] = { ...now.units[kind], ...units?.[kind] };
  return next;
}

/** The kind that already uses this id: one ad unit has one format. */
export function sharedUnit(g: GoogleAds): [UnitKind, UnitKind] | null {
  for (const [i, a] of UNIT_KINDS.entries())
    for (const b of UNIT_KINDS.slice(i + 1)) if (g.units[a].id && g.units[a].id === g.units[b].id) return [a, b];
  return null;
}

/** For the phones. A kind that is off, or has no id yet, is null. */
export function googleAdsForApp(g: GoogleAds, places: { postsGap: number; tournamentList: boolean; ownAppOpen: boolean }) {
  if (!g.on) return null;
  const id = (kind: UnitKind) => (g.units[kind].on && (g.test || g.units[kind].id) ? g.units[kind].id : null);
  return {
    test: g.test,
    units: {
      ...(Object.fromEntries(UNIT_KINDS.map((k) => [k, id(k)])) as Record<UnitKind, string | null>),
      // Never two ads at the start.
      ...(places.ownAppOpen && { app_open: null }),
    },
    posts_gap: places.postsGap,
    tournament_list: places.tournamentList,
    every_screens: g.every_screens,
    minutes_between: g.minutes_between,
    reward_minutes: g.reward_minutes,
    app_open_hours: g.app_open_hours,
    banner_off: g.banner_off,
  };
}
