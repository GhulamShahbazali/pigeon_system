export interface SuspensionState {
  isSuspended: boolean;
  /** End of the suspension; null = blocked, no end. */
  suspendedUntil: Date | null;
}

/** Whether they are kept out right now. A suspension that is over needs no job to end it. */
export function suspendedNow(s: SuspensionState, now = new Date()): boolean {
  return s.isSuspended && (s.suspendedUntil === null || s.suspendedUntil > now);
}
