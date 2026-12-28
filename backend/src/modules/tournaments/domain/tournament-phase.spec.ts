import { tournamentPhase } from './tournament-phase';

const days = ['2026-12-05', '2026-12-01', '2026-12-03'].map((d) => ({ date: new Date(`${d}T00:00:00Z`) }));

it.each([
  ['2026-11-30', 'upcoming'],
  ['2026-12-01', 'live'],
  ['2026-12-02', 'day_break'],
  ['2026-12-03', 'live'],
  ['2026-12-05', 'live'],
  ['2026-12-06', 'completed'],
])('on %s it is %s', (today, phase) => {
  expect(tournamentPhase('active', days, today)).toBe(phase);
});

it('stays completed once marked so, even before its last day', () => {
  expect(tournamentPhase('completed', days, '2026-12-02')).toBe('completed');
});
