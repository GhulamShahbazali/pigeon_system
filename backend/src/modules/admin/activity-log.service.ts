import { Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../../shared/prisma/prisma.service';

export const LOG_KINDS = ['all', 'people', 'content', 'settings'] as const;
export type LogKind = (typeof LOG_KINDS)[number];

const TARGETS: Record<Exclude<LogKind, 'all'>, string[]> = {
  people: ['user'],
  content: ['post', 'tournament', 'record', 'message', 'ad', 'broadcast'],
  settings: ['app', 'safety', 'bots', 'ads'],
};

/** Everything done in the panel, newest first. Nothing here can be changed. */
@Injectable()
export class ActivityLogService {
  constructor(private readonly prisma: PrismaService) {}

  async list(kind: LogKind, offset: number, limit: number) {
    const where: Prisma.AdminActionLogWhereInput = kind === 'all' ? {} : { targetType: { in: TARGETS[kind] } };
    const [rows, total] = await Promise.all([
      this.prisma.adminActionLog.findMany({ where, orderBy: { createdAt: 'desc' }, skip: offset, take: limit }),
      this.prisma.adminActionLog.count({ where }),
    ]);
    const ids = (type: string) => rows.filter((r) => r.targetType === type).map((r) => r.targetId);
    const [people, posts, tours, records, ads, broadcasts] = await Promise.all([
      this.prisma.user.findMany({
        where: { id: { in: [...ids('user'), ...rows.flatMap((r) => r.adminId ?? [])] } },
        select: { id: true, displayName: true },
      }),
      this.prisma.post.findMany({
        where: { id: { in: ids('post') } },
        select: { id: true, content: true, author: { select: { displayName: true } } },
      }),
      this.prisma.tournament.findMany({ where: { id: { in: ids('tournament') } }, select: { id: true, title: true } }),
      this.prisma.personalRecord.findMany({
        where: { id: { in: ids('record') } },
        select: { id: true, user: { select: { displayName: true } } },
      }),
      this.prisma.ad.findMany({ where: { id: { in: ids('ad') } }, select: { id: true, title: true } }),
      this.prisma.broadcast.findMany({ where: { id: { in: ids('broadcast') } }, select: { id: true, title: true, body: true } }),
    ]);
    const names = new Map<string, string>([
      ...people.map((p) => [p.id, p.displayName] as const),
      ...posts.map((p) => [p.id, p.content?.slice(0, 80) || `Photo by ${p.author.displayName}`] as const),
      ...tours.map((t) => [t.id, t.title] as const),
      ...records.map((r) => [r.id, r.user.displayName] as const),
      ...ads.map((a) => [a.id, a.title] as const),
      ...broadcasts.map((b) => [b.id, b.title || b.body || 'Update dialog'] as const),
    ]);
    return {
      data: rows.map((r) => ({
        id: r.id,
        at: r.createdAt.toISOString(),
        /** Null: the server did it by itself. */
        by: r.adminId ? names.get(r.adminId) ?? 'Admin' : null,
        action: r.action,
        target_type: r.targetType,
        target_id: r.targetId,
        target_name: names.get(r.targetId) ?? null,
        note: r.note,
      })),
      meta: { offset, limit, total, counts: {} },
    };
  }
}
