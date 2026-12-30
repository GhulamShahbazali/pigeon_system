import { zonedToUtc } from './tz';

describe('zonedToUtc', () => {
  it.each([
    ['06:00', '2026-12-30T01:00:00.000Z'],
    ['19:10', '2026-12-30T14:10:00.000Z'],
    ['00:05', '2026-12-29T19:05:00.000Z'],
  ])('%s in Karachi', (time, utc) => {
    expect(zonedToUtc('2026-12-30', time, 'Asia/Karachi').toISOString()).toBe(utc);
  });
});
