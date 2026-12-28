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
