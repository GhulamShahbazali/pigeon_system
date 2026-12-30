/** A landing written this long after it happened is shown as late. */
export const LATE_MS = 60 * 60 * 1000;

/** How late a landing was written, in minutes; 0 when it was in time. */
export function minutesLate(landing: Date, writtenAt: Date): number {
  const late = writtenAt.getTime() - landing.getTime();
  return late > LATE_MS ? Math.floor(late / 60000) : 0;
}
