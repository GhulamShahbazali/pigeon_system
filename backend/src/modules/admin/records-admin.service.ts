import { Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { EmitService } from '../../shared/socket/emit.service';
import { NotFoundError } from '../../shared/errors/common-errors';
import { PrismaRecordRepository } from '../records/data/prisma-record.repository';

export const RECORD_FILTERS = ['live', 'finished', 'people', 'bots'] as const;
export type RecordFilter = (typeof RECORD_FILTERS)[number];

/** Private records are never shown here, only how many there are (AD8). */
const SHOWN = { deletedAt: null, privacy: 'live' } satisfies Prisma.PersonalRecordWhereInput;
const FILTERS: Record<RecordFilter, Prisma.PersonalRecordWhereInput> = {
  live: { status: 'open' },
  finished: { status: 'completed' },
  people: { user: { isBot: false } },
  bots: { user: { isBot: true } },
};

/** What [toAdminRecord] needs to be loaded with a record. */
export const RECORD_PARTS = {
  user: { select: { id: true, displayName: true, username: true, photoUrl: true, isBot: true, timezone: true } },
  pigeons: { orderBy: { landingTime: 'asc' }, select: { id: true, pigeonName: true, landingTime: true, durationSeconds: true } },
} satisfies Prisma.PersonalRecordInclude;

export function toAdminRecord(r: Prisma.PersonalRecordGetPayload<{ include: typeof RECORD_PARTS }>) {
  return {
    id: r.id,
    date: r.recordDate.toISOString().slice(0, 10),
    fly_time: r.flyTime,
    is_live: r.status === 'open' && !r.deletedAt,
    is_deleted: !!r.deletedAt,
    went_live_at: r.wentLiveAt?.toISOString() ?? null,
    ended_at: r.endedAt?.toISOString() ?? null,
    total_pigeons: r.totalPigeons,
    returned: r.returnedCount,
    average_seconds: r.totalAvgSeconds,
    view_count: r.viewCount,
    like_count: r.likeCount,
    timezone: r.user.timezone ?? 'Asia/Karachi',
    user: {
      id: r.user.id,
      display_name: r.user.displayName,
      username: r.user.username,
      photo_url: r.user.photoUrl,
      is_bot: r.user.isBot,
    },
    pigeons: r.pigeons.map((p) => ({
      id: p.id,
      name: p.pigeonName,
      landing_time: p.landingTime.toISOString(),
      duration_seconds: p.durationSeconds,
    })),
  };
}

@Injectable()
export class RecordsAdminService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly emit: EmitService,
    private readonly repo: PrismaRecordRepository,
  ) {}

  async list(filter: RecordFilter, q: string | undefined, offset: number, limit: number) {
    const search: Prisma.PersonalRecordWhereInput = q
      ? { user: { OR: [{ displayName: { contains: q, mode: 'insensitive' } }, { username: { contains: q.toLowerCase() } }] } }
      : {};
    const where = (f: RecordFilter) => ({ AND: [SHOWN, FILTERS[f], search] });
    const [rows, privateCount, ...totals] = await Promise.all([
      this.prisma.personalRecord.findMany({
        where: where(filter),
        orderBy: [{ wentLiveAt: { sort: 'desc', nulls: 'last' } }, { createdAt: 'desc' }],
        skip: offset,
        take: limit,
        include: RECORD_PARTS,
      }),
      this.prisma.personalRecord.count({ where: { deletedAt: null, privacy: 'private' } }),
      ...RECORD_FILTERS.map((f) => this.prisma.personalRecord.count({ where: where(f) })),
    ]);
    const counts = Object.fromEntries(RECORD_FILTERS.map((f, i) => [f, totals[i]])) as Record<RecordFilter, number>;
    return {
      data: rows.map(toAdminRecord),
      meta: { offset, limit, total: counts[filter], counts, private_count: privateCount },
    };
  }

  async end(adminId: string, id: string): Promise<void> {
    await this.shown(id);
    if (!(await this.repo.end(id))) throw new NotFoundError('live record');
    this.emit.toRoom(`record:${id}`, 'record.live_ended', { record_id: id });
    await this.log(adminId, 'end', id);
  }

  /** Soft; it leaves "Live now" too. */
  async remove(adminId: string, id: string): Promise<void> {
    await this.shown(id);
    if (await this.repo.end(id)) this.emit.toRoom(`record:${id}`, 'record.live_ended', { record_id: id });
    await this.prisma.personalRecord.update({ where: { id }, data: { deletedAt: new Date() } });
    await this.log(adminId, 'delete', id);
  }

  private async shown(id: string): Promise<void> {
    if (!(await this.prisma.personalRecord.count({ where: { id, ...SHOWN } }))) throw new NotFoundError('record');
  }

  private log(adminId: string, action: 'end' | 'delete', targetId: string) {
    return this.prisma.adminActionLog.create({ data: { adminId, action, targetType: 'record', targetId } });
  }
}
