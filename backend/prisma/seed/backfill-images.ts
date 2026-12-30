/**
 * One-shot: swaps the racing photos on existing bot posts and tournament covers
 * for the current mix (almost all desi). Text posts, medicine photos and
 * anything a person uploaded stay as they are.
 *
 * WRITES to whatever DATABASE_URL points at. `--dry` only counts.
 * Run: `npx ts-node prisma/seed/backfill-images.ts [--dry]`
 */
import { PrismaClient } from '@prisma/client';
import { coverPhoto, pigeonPhoto, RACING_PHOTO_IDS } from '../../src/modules/bots/data/pigeon-photos';

const prisma = new PrismaClient();
const dry = process.argv.includes('--dry');

async function main() {
  const posts = await prisma.post.findMany({
    where: { author: { isBot: true }, deletedAt: null, OR: RACING_PHOTO_IDS.map((id) => ({ imageUrl: { contains: id } })) },
    select: { id: true },
  });
  const covers = await prisma.tournament.findMany({
    where: { organizer: { isBot: true }, deletedAt: null, OR: RACING_PHOTO_IDS.map((id) => ({ coverUrl: { contains: id } })) },
    select: { id: true },
  });
  console.log(`${posts.length} posts and ${covers.length} covers show a racing photo.`);
  if (dry) return;

  // One update per new photo, not per row: there are thousands of posts.
  const group = (rows: { id: string }[], photo: () => string) => {
    const byUrl = new Map<string, string[]>();
    for (const { id } of rows) {
      const url = photo();
      byUrl.set(url, [...(byUrl.get(url) ?? []), id]);
    }
    return byUrl;
  };
  let done = 0;
  for (const [imageUrl, ids] of group(posts, pigeonPhoto)) {
    done += (await prisma.post.updateMany({ where: { id: { in: ids } }, data: { imageUrl } })).count;
  }
  for (const [coverUrl, ids] of group(covers, coverPhoto)) {
    done += (await prisma.tournament.updateMany({ where: { id: { in: ids } }, data: { coverUrl } })).count;
  }
  console.log(`${done} updated.`);
}

main()
  .catch((e) => {
    console.error('Backfill failed:', e);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
