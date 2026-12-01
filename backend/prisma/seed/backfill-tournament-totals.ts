/**
 * One-off backfill: recompute every tournament's cached stats as the TOTAL
 * (sum) of each landed pigeon's flight duration, replacing the old average
 * values. Also re-ranks positions by total desc (nulls last).
 *
 * Safe to re-run (idempotent). Run with:
 *   npx ts-node prisma/seed/backfill-tournament-totals.ts
 */
import { PrismaClient } from '@prisma/client';

const prisma = new PrismaClient();

async function main() {
  const tournaments = await prisma.tournament.findMany({ select: { id: true } });
  console.log(`Backfilling ${tournaments.length} tournament(s)…`);

  for (const { id: tournamentId } of tournaments) {
    // 1) Per-participant / per-day stats (sum of that day's flights).
    const dayGroups = await prisma.pigeonFlight.groupBy({
      by: ['participantId', 'dayId'],
      where: { tournamentId },
      _sum: { durationSeconds: true },
      _count: { _all: true },
    });
    for (const g of dayGroups) {
      await prisma.participantDayStats.upsert({
        where: { participantId_dayId: { participantId: g.participantId, dayId: g.dayId } },
        create: {
          participantId: g.participantId,
          dayId: g.dayId,
          avgSeconds: g._sum.durationSeconds ?? null,
          returnedCount: g._count._all,
        },
        update: {
          avgSeconds: g._sum.durationSeconds ?? null,
          returnedCount: g._count._all,
        },
      });
    }

    // 2) Per-participant overall (sum of all their flights). Reset participants
    //    with no flights back to null/0 so stale averages don't linger.
    const parts = await prisma.tournamentParticipant.findMany({
      where: { tournamentId, deletedAt: null },
      select: { id: true },
    });
    const overallByParticipant = new Map<string, { sum: number | null; count: number }>();
    const partGroups = await prisma.pigeonFlight.groupBy({
      by: ['participantId'],
      where: { tournamentId },
      _sum: { durationSeconds: true },
      _count: { _all: true },
    });
    for (const g of partGroups) {
      overallByParticipant.set(g.participantId, {
        sum: g._sum.durationSeconds ?? null,
        count: g._count._all,
      });
    }
    for (const p of parts) {
      const agg = overallByParticipant.get(p.id) ?? { sum: null, count: 0 };
      await prisma.tournamentParticipant.update({
        where: { id: p.id },
        data: { overallAvgSeconds: agg.sum, overallReturnedCount: agg.count },
      });
    }

    // 3) Re-rank positions by total desc, nulls (no flights) last.
    const ranked = await prisma.tournamentParticipant.findMany({
      where: { tournamentId, deletedAt: null },
      select: { id: true, overallAvgSeconds: true },
    });
    ranked.sort((a, b) => (b.overallAvgSeconds ?? -1) - (a.overallAvgSeconds ?? -1));
    let pos = 1;
    for (const p of ranked) {
      await prisma.tournamentParticipant.update({
        where: { id: p.id },
        data: { position: pos++ },
      });
    }

    // 4) Tournament overall (sum of all flights).
    const tAgg = await prisma.pigeonFlight.aggregate({
      where: { tournamentId },
      _sum: { durationSeconds: true },
    });
    await prisma.tournament.update({
      where: { id: tournamentId },
      data: { overallAvgSeconds: tAgg._sum.durationSeconds ?? null },
    });

    console.log(`  ✓ ${tournamentId} — ${parts.length} participant(s)`);
  }

  console.log('Done.');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
