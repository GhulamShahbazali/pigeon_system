/**
 * The loft ("chhat") number of every participant: 1 for the first who joined,
 * 2 for the next, whatever the ranking says. Pass the removed ones too, so
 * nobody's number changes when a loft leaves.
 */
export function loftNumbers(everJoined: { id: string; createdAt: Date }[]): Map<string, number> {
  const inOrder = [...everJoined].sort(
    (a, b) => a.createdAt.getTime() - b.createdAt.getTime() || (a.id < b.id ? -1 : 1),
  );
  return new Map(inOrder.map((p, i) => [p.id, i + 1]));
}
