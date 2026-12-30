/**
 * How a bot tournament unfolds. Everything is derived from the ids, so the plan
 * is the same each time it is asked for: the engine only has to add what is due
 * and still missing. Nothing is lost while the server sleeps.
 */

const MINUTE = 60_000;
const HOUR = 60 * MINUTE;
const DAY = 24 * HOUR;

/** How long before the start organizers announce: 3 days to 2 weeks. */
export const LEAD_DAYS = [3, 4, 5, 7, 7, 10, 10, 14];

/** Repeatable random numbers in [0, 1) for a key. */
export function seeded(key: string): () => number {
  let h = 2166136261;
  for (let i = 0; i < key.length; i++) h = Math.imul(h ^ key.charCodeAt(i), 16777619);
  return () => {
    h = (h + 0x6d2b79f5) | 0;
    let x = Math.imul(h ^ (h >>> 15), 1 | h);
    x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x;
    return ((x ^ (x >>> 14)) >>> 0) / 4294967296;
  };
}

export function shuffled<T>(items: readonly T[], rng: () => number): T[] {
  const a = [...items];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

const minutesOf = (hhmm: string): number => {
  const [h, m] = hhmm.split(':').map(Number);
  return h * 60 + m;
};

/** Midnight before the first flying day, in the organizer's own time. */
export function registrationCloses(firstRelease: Date, flyTime: string): Date {
  return new Date(firstRelease.getTime() - minutesOf(flyTime) * MINUTE);
}

/** When a flying day's results close. */
export function dayEnds(releaseAt: Date, flyTime: string, endTime: string): Date {
  const minutes = minutesOf(endTime) - minutesOf(flyTime);
  return new Date(releaseAt.getTime() + (minutes > 0 ? minutes : minutes + 24 * 60) * MINUTE);
}

/**
 * When each participant signs up: now one, now two, now four, by day, spread
 * from the announcement until registration closes. Oldest first.
 */
export function joinTimes(tournamentId: string, announcedAt: Date, closesAt: Date): Date[] {
  const open = announcedAt.getTime();
  const close = closesAt.getTime();
  if (close - open < 5 * MINUTE) return [];
  const rng = seeded(`join:${tournamentId}`);
  const total = 5 + Math.floor(rng() * 8); // 5–12
  const groups: number[] = [];
  for (let left = total; left > 0; left -= groups[groups.length - 1]) {
    // Four at once happens, but only once, so the rest stay spread out.
    const together = [1, 1, 1, 2, 2, groups.includes(4) ? 1 : 4][Math.floor(rng() * 6)];
    groups.push(Math.min(together, left));
  }
  const times: number[] = [];
  groups.forEach((together, i) => {
    // The first ones come soon after the announcement, the rest one per stretch.
    let at = open + (i === 0 ? (0.5 + rng() * 5) * HOUR : ((i + rng()) / groups.length) * (close - open));
    const hour = ((((at - close) % DAY) + DAY) % DAY) / HOUR; // local, as `close` is midnight
    if (hour < 9) at += (9 - hour + rng() * 3) * HOUR; // nobody signs up at night
    for (let n = 0; n < together; n++) {
      times.push(Math.min(at, close - (1 + rng() * 50) * MINUTE));
      at += (2 + rng() * 25) * MINUTE;
    }
  });
  return times.map((t) => Math.max(t, open)).sort((a, b) => a - b).map((t) => new Date(t));
}

/**
 * When one participant's pigeons land on one day, earliest first. Most lofts
 * lose none to four; everyone gets at least one home.
 */
export function landingTimes(input: {
  participantId: string;
  dayId: string;
  releaseAt: Date;
  endsAt: Date;
  pigeonCount: number;
}): Date[] {
  const { participantId, dayId, releaseAt, endsAt, pigeonCount } = input;
  const loft = seeded(`loft:${participantId}`)(); // a good loft is good every day
  const rng = seeded(`land:${participantId}:${dayId}`);
  const roll = rng();
  const missing = roll < 0.35 ? 0 : roll < 0.6 ? 1 : roll < 0.8 ? 2 : roll < 0.93 ? 3 : 4;
  const home = Math.max(1, pigeonCount - missing);
  const window = endsAt.getTime() - releaseAt.getTime();
  const times = Array.from({ length: home }, () => {
    if (rng() < 0.06) return (1 + rng() * 40) * MINUTE; // sat down right after the release
    const middle = (rng() + rng() + rng()) / 3;
    return window * Math.min(0.98, 0.2 + 0.65 * middle + 0.15 * loft);
  });
  return times.sort((a, b) => a - b).map((t) => new Date(releaseAt.getTime() + Math.round(t / 1000) * 1000));
}

/** Names for the participants, each first name once. */
export function rosterNames(tournamentId: string, pool: { first: string[]; last: string[] }): string[] {
  const rng = seeded(`names:${tournamentId}`);
  const last = shuffled(pool.last, rng);
  return shuffled(pool.first, rng).map((f, i) => `${f} ${last[i % last.length]}`);
}

/** A loft flies the same pigeons every day; which of them come home differs. */
export function pigeonsHome(participantId: string, dayId: string, pool: string[], pigeonCount: number): string[] {
  const loft = shuffled([...pool].sort(), seeded(`birds:${participantId}`)).slice(0, pigeonCount);
  return shuffled(loft, seeded(`birds:${participantId}:${dayId}`));
}
