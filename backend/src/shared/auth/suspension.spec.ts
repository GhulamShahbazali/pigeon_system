import { suspendedNow } from './suspension';

const now = new Date('2026-12-30T10:00:00Z');

describe('suspendedNow', () => {
  it('lets a person in who was never suspended', () => {
    expect(suspendedNow({ isSuspended: false, suspendedUntil: null }, now)).toBe(false);
  });
  it('keeps a blocked person out without an end', () => {
    expect(suspendedNow({ isSuspended: true, suspendedUntil: null }, now)).toBe(true);
  });
  it('keeps a suspended person out until the time, then lets them in', () => {
    const suspendedUntil = new Date('2026-12-30T10:00:01Z');
    expect(suspendedNow({ isSuspended: true, suspendedUntil }, now)).toBe(true);
    expect(suspendedNow({ isSuspended: true, suspendedUntil }, new Date('2026-12-30T10:00:01Z'))).toBe(false);
  });
});
