import { dayEnds, joinTimes, landingTimes, pigeonsHome, registrationCloses, rosterNames } from './tournament-plan';

const HOUR = 3600_000;
// 06:00 in Karachi on 10 Jan
const release = new Date('2027-01-10T01:00:00Z');
const ids = Array.from({ length: 300 }, (_, i) => `id-${i}`);

describe('bot tournament plan', () => {
  it('closes registration at midnight before the first day', () => {
    expect(registrationCloses(release, '06:00').toISOString()).toBe('2027-01-09T19:00:00.000Z');
  });

  it('spreads the sign-ups between the announcement and the close', () => {
    const closes = registrationCloses(release, '06:00');
    for (const lead of [3, 7, 14]) {
      const announced = new Date(closes.getTime() - lead * 24 * HOUR + 7 * HOUR);
      for (const id of ids) {
        const times = joinTimes(id, announced, closes);
        expect(times.length).toBeGreaterThanOrEqual(5);
        expect(times.length).toBeLessThanOrEqual(12);
        expect(times[0].getTime()).toBeGreaterThan(announced.getTime());
        expect(times[times.length - 1].getTime()).toBeLessThan(closes.getTime());
        expect(times[times.length - 1].getTime() - times[0].getTime()).toBeGreaterThan(24 * HOUR);
      }
    }
  });

  it('brings every loft something home every day, and differs between lofts', () => {
    const endsAt = dayEnds(release, '06:00', '18:00');
    const missing = new Set<number>();
    for (const participantId of ids) {
      for (const dayId of ['d1', 'd2', 'd3']) {
        const times = landingTimes({ participantId, dayId, releaseAt: release, endsAt, pigeonCount: 7 });
        expect(times.length).toBeGreaterThanOrEqual(1);
        expect(times.length).toBeLessThanOrEqual(7);
        expect(times[0].getTime()).toBeGreaterThanOrEqual(release.getTime() + 60_000);
        expect(times[times.length - 1].getTime()).toBeLessThanOrEqual(endsAt.getTime());
        missing.add(7 - times.length);
      }
    }
    expect([...missing].sort()).toEqual([0, 1, 2, 3, 4]);
    expect(landingTimes({ participantId: 'p', dayId: 'd', releaseAt: release, endsAt, pigeonCount: 1 })).toHaveLength(1);
  });

  it('gives the same answer every time, with no name twice', () => {
    const pool = { first: ['A', 'B', 'C', 'D'], last: ['X', 'Y'] };
    expect(rosterNames('t', pool)).toEqual(rosterNames('t', pool));
    expect(new Set(rosterNames('t', pool)).size).toBe(4);
    const birds = ['Raja', 'Rani', 'Moti', 'Tara', 'Baaz'];
    expect(pigeonsHome('p', 'd1', birds, 3)).toEqual(pigeonsHome('p', 'd1', [...birds].reverse(), 3));
    expect([...pigeonsHome('p', 'd1', birds, 3)].sort()).toEqual([...pigeonsHome('p', 'd2', birds, 3)].sort());
  });
});
