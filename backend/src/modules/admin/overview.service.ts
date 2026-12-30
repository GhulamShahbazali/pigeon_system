import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { BotsAdminService } from '../bots/services/bots-admin.service';
import { SafetyAdminService } from '../moderation/safety-admin.service';
import { lastDays, PANEL_TZ, startOfPanelDay } from '../../shared/date/panel-time';

const DAYS = 14;

/** What is real, what is bots, and what waits for the SuperAdmin. */
@Injectable()
export class OverviewService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly bots: BotsAdminService,
    private readonly safety: SafetyAdminService,
  ) {}

  async get() {
    const days = lastDays(DAYS);
    const alive = { deletedAt: null };
    const split = async (count: (isBot: boolean) => Promise<number>) => {
      const [real, bots] = await Promise.all([count(false), count(true)]);
      return { real, bots };
    };
    const [people, tournaments, posts, liveRecords, joined, phones, suspended, bots, safety] = await Promise.all([
      split((isBot) => this.prisma.user.count({ where: { ...alive, isBot, role: 'user' } })),
      split((isBot) => this.prisma.tournament.count({ where: { ...alive, organizer: { isBot } } })),
      split((isBot) => this.prisma.post.count({ where: { ...alive, author: { isBot } } })),
      split((isBot) => this.prisma.personalRecord.count({ where: { ...alive, privacy: 'live', status: 'open', user: { isBot } } })),
      this.prisma.$queryRaw<{ day: string; n: number }[]>`
        SELECT to_char((created_at AT TIME ZONE 'UTC') AT TIME ZONE ${PANEL_TZ}, 'YYYY-MM-DD') AS day, count(*)::int AS n
        FROM users
        WHERE is_bot = false AND role = 'user' AND deleted_at IS NULL AND created_at >= ${startOfPanelDay(days[0])}
        GROUP BY 1`,
      this.prisma.userDevice.groupBy({
        by: ['appVersion'],
        where: { user: { isBot: false, role: 'user', deletedAt: null } },
        _count: true,
        orderBy: { _count: { appVersion: 'desc' } },
      }),
      this.prisma.user.count({ where: { ...alive, isSuspended: true } }),
      this.bots.overview(),
      this.safety.counts(),
    ]);
    const on = new Map(joined.map((j) => [j.day, j.n]));
    return {
      people,
      tournaments,
      posts,
      live_records: liveRecords,
      suspended,
      new_people: days.map((day) => ({ day, count: on.get(day) ?? 0 })),
      phones: phones.map((p) => ({ version: p.appVersion, count: p._count })),
      bots: {
        enabled: bots.enabled,
        total: bots.total_bots,
        awake: bots.awake_now,
        worked_hours: bots.worked_hours,
        hours_so_far: bots.hours_so_far,
      },
      safety,
    };
  }
}
