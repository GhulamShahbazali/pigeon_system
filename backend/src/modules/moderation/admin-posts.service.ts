import { Injectable } from '@nestjs/common';
import { AdminActionType, Prisma } from '@prisma/client';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { NotFoundError } from '../../shared/errors/common-errors';

export type PostFilter = 'all' | 'people' | 'bots' | 'reported' | 'hidden';

/** Hidden until someone shows it again. */
const FOREVER = new Date('2999-01-01T00:00:00Z');

const CHANGES = {
  pin: () => ({ pinnedAt: new Date() }),
  unpin: () => ({ pinnedAt: null }),
  hide: () => ({ hiddenUntil: FOREVER, pinnedAt: null }),
  show: () => ({ hiddenUntil: null }),
  remove: () => ({ deletedAt: new Date(), pinnedAt: null }),
} satisfies Partial<Record<AdminActionType, () => Prisma.PostUpdateManyMutationInput>>;

export type PostAction = keyof typeof CHANGES;
export const POST_ACTIONS = Object.keys(CHANGES) as [PostAction, ...PostAction[]];

/** Every post by anyone, and what the SuperAdmin does with it. */
@Injectable()
export class AdminPostsService {
  constructor(private readonly prisma: PrismaService) {}

  async list(o: { filter: PostFilter; q?: string; authorId?: string; offset: number; limit: number }) {
    const reported = (
      await this.prisma.report.findMany({
        where: { targetType: 'post', status: 'open' },
        distinct: ['targetId'],
        select: { targetId: true },
      })
    ).map((r) => r.targetId);

    const filters: Record<PostFilter, Prisma.PostWhereInput> = {
      all: {},
      people: { author: { isBot: false } },
      bots: { author: { isBot: true } },
      reported: { id: { in: reported } },
      hidden: { hiddenUntil: { gt: new Date() } },
    };
    const where = (f: PostFilter): Prisma.PostWhereInput => ({
      AND: [
        { deletedAt: null, author: { deletedAt: null } },
        o.authorId ? { authorId: o.authorId } : {},
        filters[f],
        o.q
          ? {
              OR: [
                { content: { contains: o.q, mode: 'insensitive' } },
                { author: { displayName: { contains: o.q, mode: 'insensitive' } } },
                { author: { username: { contains: o.q.toLowerCase() } } },
              ],
            }
          : {},
      ],
    });
    const names = Object.keys(filters) as PostFilter[];
    const [rows, ...totals] = await Promise.all([
      this.prisma.post.findMany({
        where: where(o.filter),
        orderBy: [{ pinnedAt: { sort: 'desc', nulls: 'last' } }, { createdAt: 'desc' }],
        skip: o.offset,
        take: o.limit,
        include: { author: { select: { id: true, displayName: true, username: true, photoUrl: true, isBot: true } } },
      }),
      ...names.map((f) => this.prisma.post.count({ where: where(f) })),
    ]);
    const counts = Object.fromEntries(names.map((f, i) => [f, totals[i]])) as Record<PostFilter, number>;
    const isReported = new Set(reported);
    return {
      data: rows.map((p) => ({
        id: p.id,
        content: p.content,
        image_url: p.imageUrl,
        like_count: p.likeCount,
        view_count: p.viewCount,
        share_count: p.shareCount,
        is_pinned: !!p.pinnedAt,
        is_hidden: !!p.hiddenUntil && p.hiddenUntil > new Date(),
        is_reported: isReported.has(p.id),
        created_at: p.createdAt.toISOString(),
        author: {
          id: p.author.id,
          display_name: p.author.displayName,
          username: p.author.username,
          photo_url: p.author.photoUrl,
          is_bot: p.author.isBot,
        },
      })),
      meta: { offset: o.offset, limit: o.limit, total: counts[o.filter], counts },
    };
  }

  async act(adminId: string, id: string, action: PostAction): Promise<void> {
    const done = await this.prisma.post.updateMany({ where: { id, deletedAt: null }, data: CHANGES[action]() });
    if (!done.count) throw new NotFoundError('post');
    if (action === 'hide' || action === 'remove') {
      await this.prisma.report.updateMany({
        where: { targetType: 'post', targetId: id, status: 'open' },
        data: { status: 'actioned' },
      });
    }
    await this.prisma.adminActionLog.create({ data: { adminId, action, targetType: 'post', targetId: id } });
  }
}
