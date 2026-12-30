import { Inject, Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../../../shared/prisma/prisma.service';
import { PANEL_TZ, panelHour, startOfPanelDay } from '../../../shared/date/panel-time';
import { isAwakeInWindow } from '../domain/awake';
import {
  ActiveSource,
  BotConfig,
  IBotConfigRepository,
  IBotState,
} from '../domain/bot.repositories';
import { IContentProvider } from '../domain/content-provider.port';
import { BOT_CONFIG_REPOSITORY, BOT_STATE, CONTENT_PROVIDER } from '../domain/tokens';

const METRICS = ['posts', 'likes', 'views', 'follows'] as const;
type Metric = (typeof METRICS)[number];

@Injectable()
export class BotsAdminService {
  constructor(
    private readonly prisma: PrismaService,
    @Inject(BOT_CONFIG_REPOSITORY) private readonly config: IBotConfigRepository,
    @Inject(BOT_STATE) private readonly state: IBotState,
    @Inject(CONTENT_PROVIDER) private readonly content: IContentProvider,
  ) {}

  getConfig() {
    return this.config.get();
  }
  async updateConfig(adminId: string, patch: Partial<BotConfig>) {
    const next = await this.config.update(patch);
    await this.log(adminId, JSON.stringify(patch));
    return next;
  }

  private log(adminId: string, note: string) {
    return this.prisma.adminActionLog.create({
      data: { adminId, action: 'settings', targetType: 'bots', targetId: 'bots', note },
    });
  }

  /** What the bots did today, on Pakistan's clock. */
  async overview() {
    const since = startOfPanelDay();
    const bot = { isBot: true };
    const today = { createdAt: { gte: since } };
    const [config, source, manual, bots, hours, tournaments, records, liveRecordsNow] = await Promise.all([
      this.config.get(),
      this.state.getActiveSource(),
      this.state.getManualSelection(),
      this.prisma.user.findMany({
        where: { isBot: true, deletedAt: null },
        select: { id: true, activeStartHour: true, activeEndHour: true },
      }),
      this.hourly(since),
      this.prisma.tournament.count({ where: { organizer: bot, ...today } }),
      this.prisma.personalRecord.count({ where: { user: bot, ...today } }),
      // Live now, whenever it began: what shows in "Live now".
      this.prisma.personalRecord.count({ where: { user: bot, privacy: 'live', status: 'open', deletedAt: null } }),
    ]);
    const utcHour = new Date().getUTCHours();
    const picked = new Set(manual);
    const awake = bots.filter((b) =>
      source === 'manual' ? picked.has(b.id) : isAwakeInWindow(b.activeStartHour, b.activeEndHour, utcHour),
    ).length;
    const now = panelHour();
    const sum = (m: Metric) => hours[m].reduce((x, y) => x + y, 0);
    return {
      enabled: config.enabled,
      active_source: source,
      total_bots: bots.length,
      awake_now: awake,
      now_hour: now,
      hours,
      hours_so_far: now + 1,
      worked_hours: Array.from({ length: now + 1 }, (_, h) => METRICS.some((m) => hours[m][h] > 0)).filter(Boolean).length,
      today: { posts: sum('posts'), likes: sum('likes'), views: sum('views'), follows: sum('follows'), tournaments, records },
      per_day: { tournaments: config.tournamentsPerDay, records: config.recordsPerDay },
      live_records_now: liveRecordsNow,
    };
  }

  /** How many of each the bots made in every hour since [since]. */
  private async hourly(since: Date): Promise<Record<Metric, number[]>> {
    const by = (table: string, person: string) =>
      this.prisma.$queryRaw<{ h: number; n: number }[]>(Prisma.sql`
        SELECT extract(hour FROM (x.created_at AT TIME ZONE 'UTC') AT TIME ZONE ${PANEL_TZ})::int AS h, count(*)::int AS n
        FROM ${Prisma.raw(table)} x JOIN users u ON u.id = x.${Prisma.raw(person)}
        WHERE u.is_bot AND x.created_at >= ${since}
        GROUP BY 1`);
    const rows = await Promise.all([
      by('posts', 'author_id'),
      by('post_likes', 'user_id'),
      by('post_views', 'user_id'),
      by('follows', 'follower_id'),
    ]);
    const day = (r: { h: number; n: number }[]) => {
      const out = Array<number>(24).fill(0);
      for (const { h, n } of r) out[h] = n;
      return out;
    };
    return { posts: day(rows[0]), likes: day(rows[1]), views: day(rows[2]), follows: day(rows[3]) };
  }

  async roster(q: string | undefined, offset: number, limit: number) {
    const hour = new Date().getUTCHours();
    const where: Prisma.UserWhereInput = {
      isBot: true,
      deletedAt: null,
      ...(q && {
        OR: [
          { displayName: { contains: q, mode: 'insensitive' } },
          { username: { contains: q.toLowerCase() } },
          { city: { contains: q, mode: 'insensitive' } },
        ],
      }),
    };
    const [rows, total] = await Promise.all([
      this.prisma.user.findMany({
        where,
        orderBy: { createdAt: 'asc' },
        skip: offset,
        take: limit,
        select: {
          id: true, displayName: true, username: true, photoUrl: true,
          countryCode: true, city: true, activeStartHour: true, activeEndHour: true,
          followerCount: true,
        },
      }),
      this.prisma.user.count({ where }),
    ]);
    const data = rows.map((b) => ({
      id: b.id,
      display_name: b.displayName,
      username: b.username,
      photo_url: b.photoUrl,
      country_code: b.countryCode,
      city: b.city,
      active_start_hour: b.activeStartHour,
      active_end_hour: b.activeEndHour,
      follower_count: b.followerCount,
      awake_now: isAwakeInWindow(b.activeStartHour, b.activeEndHour, hour),
    }));
    return { data, total };
  }

  getActiveSource() {
    return this.state.getActiveSource();
  }
  async setActiveSource(adminId: string, source: ActiveSource) {
    await this.state.setActiveSource(source);
    await this.log(adminId, source === 'manual' ? 'awake: the picked ones' : 'awake: by their hours');
  }
  getManualSelection() {
    return this.state.getManualSelection();
  }
  async setManualSelection(adminId: string, ids: string[]) {
    await this.state.setManualSelection(ids);
    await this.log(adminId, `picked ${ids.length} bots`);
  }

  contentPools() {
    return this.content.pools();
  }
}
