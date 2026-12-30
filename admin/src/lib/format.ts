const valid = (iso: string | null | undefined) => {
  const d = iso ? new Date(iso) : null;
  return d && !Number.isNaN(d.getTime()) ? d : null;
};

export const fmtDate = (iso: string | null | undefined) =>
  valid(iso)?.toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' }) ?? 'Never';

export const fmtTime = (iso: string | null | undefined) =>
  valid(iso)?.toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' }) ?? '';

export const fmtDateTime = (iso: string | null | undefined) =>
  valid(iso) ? `${fmtDate(iso)}, ${fmtTime(iso)}` : 'Never';

/** "Today", "Yesterday" or the date, on this computer's calendar or that of [timeZone]. */
export function fmtDay(iso: string, timeZone?: string, year = true): string {
  const day = (d: Date) => d.toLocaleDateString('en-CA', { timeZone });
  const ago = Math.round((Date.parse(day(new Date())) - Date.parse(day(new Date(iso)))) / 864e5);
  return ago === 0 ? 'Today' : ago === 1 ? 'Yesterday' : fmtCalendar(day(new Date(iso)), year || day(new Date(iso)).slice(0, 4) !== day(new Date()).slice(0, 4));
}

/** "just now", "5 minutes ago", "3 hours ago", then the date. */
export function fmtAgo(iso: string | null | undefined): string {
  const d = valid(iso);
  if (!d) return 'never';
  const min = Math.floor((Date.now() - d.getTime()) / 60000);
  const say = (n: number, unit: string) => `${n} ${unit}${n === 1 ? '' : 's'} ago`;
  if (min < 1) return 'just now';
  if (min < 60) return say(min, 'minute');
  if (min < 24 * 60) return say(Math.floor(min / 60), 'hour');
  return min < 7 * 24 * 60 ? say(Math.floor(min / 1440), 'day') : fmtDate(iso);
}

export const fmtCount = (n: number) => n.toLocaleString('en-US');

/** "9h 05m" */
export const fmtFlew = (seconds: number) =>
  `${Math.floor(seconds / 3600)}h ${String(Math.floor((seconds % 3600) / 60)).padStart(2, '0')}m`;

/** A calendar date like 2026-12-30, without moving it between time zones. */
export const fmtCalendar = (ymd: string, year = false) =>
  new Date(`${ymd}T00:00:00Z`).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', timeZone: 'UTC', ...(year ? { year: 'numeric' } : {}) });

/** The time on the clock of [timeZone]. */
export const fmtTimeIn = (iso: string, timeZone: string) =>
  new Date(iso).toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit', timeZone });

/** The same as "14:05", for a time field. */
export const clockIn = (iso: string, timeZone: string) =>
  new Date(iso).toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit', hourCycle: 'h23', timeZone });

/** "06:00" → "6:00 AM" */
export const fmtClock = (hhmm: string) => fmtTimeIn(`2000-01-01T${hhmm.slice(0, 5)}:00Z`, 'UTC');
