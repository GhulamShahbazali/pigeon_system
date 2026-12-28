export type TournamentPhase = 'upcoming' | 'live' | 'day_break' | 'completed';

/**
 * Where a tournament stands today, derived from its flying days. Nothing flips
 * the stored `status` when the last day passes, so it can't be trusted alone.
 * [today] is YYYY-MM-DD in the relevant timezone.
 *
 * day_break = started and not finished, but nobody flies today (the gap in an
 * alternate-days schedule).
 */
export function tournamentPhase(status: string, days: { date: Date }[], today: string): TournamentPhase {
  if (status === 'completed') return 'completed';
  const dates = days.map((d) => d.date.toISOString().slice(0, 10)).sort();
  if (!dates.length || today < dates[0]) return 'upcoming';
  if (today > dates[dates.length - 1]) return 'completed';
  return dates.includes(today) ? 'live' : 'day_break';
}

/** Today's date (YYYY-MM-DD) in an IANA timezone. */
export function getTodayInTimezone(tz: string): string {
  try {
    const formatter = new Intl.DateTimeFormat('en-CA', { timeZone: tz, year: 'numeric', month: '2-digit', day: '2-digit' });
    return formatter.format(new Date());
  } catch {
    return new Date().toISOString().slice(0, 10);
  }
}
