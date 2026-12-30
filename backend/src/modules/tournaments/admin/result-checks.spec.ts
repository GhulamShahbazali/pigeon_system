import { minutesLate } from './result-checks';

describe('minutesLate', () => {
  const landed = new Date('2026-12-30T08:35:00Z');
  const after = (min: number) => new Date(landed.getTime() + min * 60000);
  it('is 0 up to an hour, and when written before the landing', () => {
    expect([minutesLate(landed, after(60)), minutesLate(landed, after(-30))]).toEqual([0, 0]);
  });
  it('counts the minutes after that', () => {
    expect(minutesLate(landed, after(195))).toBe(195);
  });
});
