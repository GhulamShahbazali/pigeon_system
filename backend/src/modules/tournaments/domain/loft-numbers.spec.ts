import { loftNumbers } from './loft-numbers';

const at = (id: string, minute: number) => ({ id, createdAt: new Date(Date.UTC(2026, 11, 1, 6, minute)) });

it('numbers lofts as they joined, not as they are listed', () => {
  expect([...loftNumbers([at('c', 30), at('a', 10), at('b', 20)])]).toEqual([['a', 1], ['b', 2], ['c', 3]]);
});

it('gives two that joined at the same moment the same numbers every time', () => {
  expect(loftNumbers([at('y', 5), at('x', 5)])).toEqual(loftNumbers([at('x', 5), at('y', 5)]));
});
