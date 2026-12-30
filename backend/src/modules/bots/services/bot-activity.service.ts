import { Inject, Injectable } from '@nestjs/common';
import { PostUseCases } from '../../posts/post.use-cases';
import { PrismaPostRepository } from '../../posts/data/prisma-post.repository';
import { SocialUseCases } from '../../social/domain/social.use-cases';
import { RecordUseCases } from '../../records/record.use-cases';
import { PrismaService } from '../../../shared/prisma/prisma.service';
import { IContentProvider } from '../domain/content-provider.port';
import { CONTENT_PROVIDER } from '../domain/tokens';

const pad = (n: number) => String(n).padStart(2, '0');
const rand = <T>(a: T[]): T => a[Math.floor(Math.random() * a.length)];

/**
 * The bot engine's actions, each a thin wrapper over the EXISTING use-cases —
 * no divergent path, so every counter / dedup / notification / socket emit is
 * the real one. Tournaments live in BotTournamentService.
 */
@Injectable()
export class BotActivityService {
  constructor(
    private readonly posts: PostUseCases,
    private readonly postRepo: PrismaPostRepository,
    private readonly social: SocialUseCases,
    private readonly records: RecordUseCases,
    private readonly prisma: PrismaService,
    @Inject(CONTENT_PROVIDER) private readonly content: IContentProvider,
  ) {}

  async doPost(botId: string): Promise<boolean> {
    const { caption, imageUrl } = this.content.pickPost();
    const r = await this.posts.create(botId, caption, imageUrl ?? undefined);
    return r.ok;
  }

  async doLike(postId: string, botId: string): Promise<boolean> {
    try {
      await this.posts.like(postId, botId);
      return true;
    } catch {
      return false;
    }
  }

  async doView(botId: string, postIds: string[]): Promise<void> {
    for (const id of postIds) await this.postRepo.view(id, botId).catch(() => null);
  }

  async doFollow(botId: string, followeeId: string): Promise<boolean> {
    const r = await this.social.follow(botId, followeeId);
    return r.ok;
  }

  /** Create a live personal record and go live with (at most) a single early
   *  bird home. The remaining pigeons land one at a time over real time via
   *  doLiveRecordTick, so a watcher sees the count tick up gradually instead of
   *  every pigeon appearing the instant the record goes live. */
  async doRecord(botId: string): Promise<string | null> {
    const user = await this.prisma.user.findUnique({ where: { id: botId }, select: { timezone: true } });
    const tz = user?.timezone ?? 'Asia/Karachi';
    const now = new Date();

    // Morning fly time: 05:30 to 06:45 local time
    const flyHour = rand([5, 6]);
    const flyMin = rand([0, 15, 30, 45]);
    const flyTime = `${pad(flyHour)}:${pad(flyMin)}`;
    const today = new Intl.DateTimeFormat('en-CA', { timeZone: tz }).format(now);

    const totalPigeons = rand([3, 5, 7, 9]);
    const rec: any = await this.records.create(botId, {
      recordDate: today,
      flyTime,
      totalPigeons,
      privacy: 'live',
    });
    if (!rec?.id) return null;

    const live = await this.records.goLive(botId, rec.id);
    if (!live.ok) return null;

    // Fetch the persisted releaseAt and, if the birds have already had enough
    // time to start coming home (release was > 45 min ago), seed ONE early bird
    // so the record doesn't look stuck at zero. Everything else trickles in.
    const summary = await this.prisma.personalRecord.findUnique({
      where: { id: rec.id },
      select: { releaseAt: true },
    });
    const releaseAt = summary?.releaseAt ?? now;
    if (now.getTime() - releaseAt.getTime() > 45 * 60000) {
      const nm = this.content.pigeonNames(1)[0] ?? 'Pigeon 1';
      const landing = new Date(releaseAt.getTime() + (30 + Math.floor(Math.random() * 120)) * 60000);
      if (landing.getTime() <= now.getTime()) {
        await this.records.addPigeon(botId, rec.id, nm, landing).catch(() => null);
      }
    }
    return rec.id;
  }

  /**
   * One gradual landing: pick a still-open live bot record that hasn't had all
   * its pigeons return and add exactly ONE more landing (landing = now, so the
   * duration reflects the real elapsed flight time). Returns true if a landing
   * was recorded. Best-effort — never throws.
   */
  async doLiveRecordTick(botIds: string[]): Promise<boolean> {
    if (botIds.length === 0) return false;
    const now = new Date();
    try {
      const candidates = await this.prisma.personalRecord.findMany({
        where: {
          userId: { in: botIds },
          privacy: 'live',
          status: 'open',
          deletedAt: null,
          releaseAt: { lt: now },
        },
        select: {
          id: true,
          userId: true,
          totalPigeons: true,
          _count: { select: { pigeons: true } },
          pigeons: { select: { pigeonName: true } },
        },
        take: 80,
      });
      const incomplete = candidates.filter((r) => r._count.pigeons < r.totalPigeons);
      if (incomplete.length === 0) return false;

      const rec = rand(incomplete);
      const used = new Set(rec.pigeons.map((p) => p.pigeonName));
      const name =
        this.content.pigeonNames(rec.totalPigeons + 6).find((n) => !used.has(n)) ??
        `Pigeon ${rec._count.pigeons + 1}`;
      const r = await this.records.addPigeon(rec.userId, rec.id, name, now).catch(() => null);
      return !!(r && r.ok);
    } catch {
      return false;
    }
  }
}
