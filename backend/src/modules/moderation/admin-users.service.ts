import { Injectable } from '@nestjs/common';
import { AdminActionType, NoticeKind, Prisma } from '@prisma/client';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { EmitService } from '../../shared/socket/emit.service';
import { SessionsService } from '../../shared/auth/sessions.service';
import { suspendedNow } from '../../shared/auth/suspension';
import { ConflictError, ForbiddenError, NotFoundError } from '../../shared/errors/common-errors';
import { NotificationsService } from '../notifications/notifications.service';
import { AdminTournamentsService } from '../tournaments/admin/admin-tournaments.service';
import { AdminPostsService } from './admin-posts.service';

export type UserFilter = 'people' | 'bots' | 'suspended' | 'all';

const FILTERS: Record<UserFilter, Prisma.UserWhereInput> = {
  people: { isBot: false, role: 'user' },
  bots: { isBot: true },
  suspended: { isSuspended: true },
  all: {},
};

const listed = {
  id: true,
  displayName: true,
  username: true,
  email: true,
  photoUrl: true,
  city: true,
  countryCode: true,
  role: true,
  isBot: true,
  isSuspended: true,
  suspendedUntil: true,
  followerCount: true,
  createdAt: true,
  lastActiveAt: true,
} satisfies Prisma.UserSelect;

type ListedUser = Prisma.UserGetPayload<{ select: typeof listed }>;

const iso = (d: Date | null | undefined) => d?.toISOString() ?? null;

function toListed(u: ListedUser) {
  return {
    id: u.id,
    display_name: u.displayName,
    username: u.username,
    email: u.email,
    photo_url: u.photoUrl,
    city: u.city,
    country_code: u.countryCode,
    role: u.role,
    is_bot: u.isBot,
    state: !suspendedNow(u) ? 'active' : u.suspendedUntil ? 'suspended' : 'blocked',
    suspended_until: suspendedNow(u) ? iso(u.suspendedUntil) : null,
    follower_count: u.followerCount,
    created_at: iso(u.createdAt),
    last_active_at: iso(u.lastActiveAt),
  };
}

export interface NoticeInput {
  title?: string | null;
  body?: string | null;
  reason?: string | null;
  strict?: boolean;
  /** Also send it to their phone as a notification. */
  push?: boolean;
}

export interface SuspendInput {
  title?: string | null;
  message?: string | null;
  until: Date | null;
  hideContent: boolean;
}

export type ActivityKind = 'all' | 'tournaments' | 'posts' | 'records' | 'social';

/** Newest of each kind; the list shows the newest 100 of all. */
const EVENTS = 40;
const byNewest = { createdAt: 'desc' as const };

/** Everything the SuperAdmin can see about, and do to, one person. */
@Injectable()
export class AdminUsersService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly emit: EmitService,
    private readonly sessions: SessionsService,
    private readonly notifications: NotificationsService,
    private readonly posts: AdminPostsService,
    private readonly tournaments: AdminTournamentsService,
  ) {}

  async list(filter: UserFilter, q: string | undefined, offset: number, limit: number) {
    const search: Prisma.UserWhereInput = q
      ? {
          OR: [
            { username: { contains: q.toLowerCase() } },
            { displayName: { contains: q, mode: 'insensitive' } },
            { email: { contains: q, mode: 'insensitive' } },
          ],
        }
      : {};
    const where = (f: UserFilter): Prisma.UserWhereInput => ({ AND: [{ deletedAt: null }, FILTERS[f], search] });
    const [rows, people, bots, suspended, all] = await Promise.all([
      this.prisma.user.findMany({
        where: where(filter),
        orderBy: { createdAt: 'desc' },
        skip: offset,
        take: limit,
        select: listed,
      }),
      ...(['people', 'bots', 'suspended', 'all'] as const).map((f) => this.prisma.user.count({ where: where(f) })),
    ]);
    const counts = { people, bots, suspended, all };
    return { data: rows.map(toListed), meta: { offset, limit, total: counts[filter], counts } };
  }

  async detail(id: string) {
    const u = await this.prisma.user.findFirst({
      where: { id, deletedAt: null },
      select: {
        ...listed,
        bio: true,
        authProvider: true,
        languageCode: true,
        timezone: true,
        followingCount: true,
        contentHidden: true,
        devices: {
          orderBy: { lastUsedAt: 'desc' },
          select: { deviceType: true, appVersion: true, lastUsedAt: true, fcmToken: true },
        },
      },
    });
    if (!u) throw new NotFoundError('user');
    const mine = { userId: id };
    const [tournaments, posts, records, liveRecords, reports, notices, suspensions, notes] = await Promise.all([
      this.prisma.tournament.count({ where: { organizerId: id, deletedAt: null } }),
      this.prisma.post.count({ where: { authorId: id, deletedAt: null } }),
      this.prisma.personalRecord.count({ where: { ...mine, deletedAt: null } }),
      this.prisma.personalRecord.count({ where: { ...mine, deletedAt: null, privacy: 'live' } }),
      this.reportsAgainst(id),
      this.prisma.userNotice.findMany({ where: mine, orderBy: byNewest, take: 20 }),
      this.prisma.userSuspension.findMany({ where: mine, orderBy: byNewest, take: 20 }),
      this.prisma.adminNote.findMany({ where: mine, orderBy: byNewest, take: 50 }),
    ]);
    return {
      ...toListed(u),
      bio: u.bio,
      auth_provider: u.authProvider,
      language_code: u.languageCode,
      timezone: u.timezone,
      following_count: u.followingCount,
      content_hidden: u.contentHidden,
      devices: u.devices.map((d) => ({
        platform: d.deviceType,
        app_version: d.appVersion,
        last_used_at: iso(d.lastUsedAt),
        gets_notifications: !!d.fcmToken,
      })),
      counts: {
        tournaments,
        posts,
        records,
        live_records: liveRecords,
        reports: reports.length,
        warnings: notices.filter((n) => n.kind === 'warning').length,
        suspensions: suspensions.length,
      },
      reports: reports.map((r) => ({
        id: r.id,
        target_type: r.targetType,
        target_id: r.targetId,
        reason: r.reason,
        note: r.note,
        status: r.status,
        created_at: iso(r.createdAt),
      })),
      notices: notices.map((n) => ({
        id: n.id,
        kind: n.kind,
        title: n.title,
        body: n.body,
        reason: n.reason,
        strict: n.strict,
        created_at: iso(n.createdAt),
        acked_at: iso(n.ackedAt),
        cancelled_at: iso(n.cancelledAt),
      })),
      suspensions: suspensions.map((s) => ({
        id: s.id,
        title: s.title,
        reason: s.reason,
        until: iso(s.suspendedUntil),
        created_at: iso(s.createdAt),
        lifted_at: iso(s.liftedAt),
      })),
      notes: notes.map((n) => ({ id: n.id, text: n.text, created_at: iso(n.createdAt) })),
    };
  }

  /** Reports about the person, and about what they posted or organized. */
  private async reportsAgainst(id: string) {
    const [posts, tournaments] = await Promise.all([
      this.prisma.post.findMany({ where: { authorId: id }, select: { id: true } }),
      this.prisma.tournament.findMany({ where: { organizerId: id }, select: { id: true } }),
    ]);
    return this.prisma.report.findMany({
      where: { targetId: { in: [id, ...posts.map((p) => p.id), ...tournaments.map((t) => t.id)] } },
      orderBy: byNewest,
      take: 50,
    });
  }

  /** What they did, newest first. Private records are left out (AD8). */
  async activity(id: string, kind: ActivityKind) {
    const wants = (k: ActivityKind) => kind === 'all' || kind === k;
    const page = { orderBy: byNewest, take: EVENTS };
    const ev = (type: string, at: Date, target_type: string, target_id: string, text: string | null = null) => ({
      type,
      at: at.toISOString(),
      text,
      target_type,
      target_id,
    });

    const [tours, posts, records, postLikes, tourLikes, follows, notices, suspensions] = await Promise.all([
      wants('tournaments') ? this.prisma.tournament.findMany({ where: { organizerId: id }, ...page }) : [],
      wants('posts') ? this.prisma.post.findMany({ where: { authorId: id }, ...page }) : [],
      wants('records')
        ? this.prisma.personalRecord.findMany({
            where: { userId: id, privacy: 'live', wentLiveAt: { not: null } },
            orderBy: { wentLiveAt: 'desc' },
            take: EVENTS,
          })
        : [],
      wants('social') ? this.prisma.postLike.findMany({ where: { userId: id }, ...page }) : [],
      wants('social') ? this.prisma.tournamentLike.findMany({ where: { userId: id }, ...page }) : [],
      wants('social') ? this.prisma.follow.findMany({ where: { followerId: id }, ...page }) : [],
      kind === 'all' ? this.prisma.userNotice.findMany({ where: { userId: id }, ...page }) : [],
      kind === 'all' ? this.prisma.userSuspension.findMany({ where: { userId: id }, ...page }) : [],
    ]);
    const events = [
      ...tours.map((t) => ev('tournament_created', t.createdAt, 'tournament', t.id)),
      ...posts.map((p) => ev('post_created', p.createdAt, 'post', p.id)),
      ...records.map((r) => ev('went_live', r.wentLiveAt!, 'record', r.id)),
      ...postLikes.map((l) => ev('liked_post', l.createdAt, 'post', l.postId)),
      ...tourLikes.map((l) => ev('liked_tournament', l.createdAt, 'tournament', l.tournamentId)),
      ...follows.map((f) => ev('followed', f.createdAt, 'user', f.followeeId)),
      ...notices.map((n) => ev(`got_${n.kind}`, n.createdAt, 'notice', n.id, n.body)),
      ...notices.flatMap((n) => (n.ackedAt ? [ev(`read_${n.kind}`, n.ackedAt, 'notice', n.id, n.title ?? n.body)] : [])),
      ...suspensions.map((s) => ev(s.suspendedUntil ? 'suspended' : 'blocked', s.createdAt, 'user', id, s.reason)),
    ]
      .sort((a, b) => b.at.localeCompare(a.at))
      .slice(0, 100);

    // What each one is about, only for those that are shown.
    const about = (type: string) => [...new Set(events.filter((e) => e.target_type === type).map((e) => e.target_id))];
    const [postOf, tourOf, people] = await Promise.all([
      this.posts.byIds(about('post')),
      this.tournaments.byIds(about('tournament')),
      this.prisma.user.findMany({ where: { id: { in: about('user') } }, select: listed }),
    ]);
    const personOf = new Map(people.map((u) => [u.id, toListed(u)]));
    const recordOf = new Map(records.map((r) => [r.id, r]));
    return events.map((e) => {
      const r = e.type === 'went_live' ? recordOf.get(e.target_id) : undefined;
      return {
        ...e,
        post: postOf.get(e.target_id) ?? null,
        tournament: tourOf.get(e.target_id) ?? null,
        person: e.type === 'followed' ? (personOf.get(e.target_id) ?? null) : null,
        record: r
          ? {
              total_pigeons: r.totalPigeons,
              returned: r.returnedCount,
              is_live: r.status === 'open' && !r.deletedAt,
              is_deleted: !!r.deletedAt,
              like_count: r.likeCount,
              view_count: r.viewCount,
            }
          : null,
      };
    });
  }

  // ---- actions ----

  /** Puts a dialog in front of them; it stays until they close it. */
  async sendNotice(adminId: string, userId: string, kind: NoticeKind, input: NoticeInput) {
    await this.mustBeOrdinary(userId);
    // A new update request replaces the open one, so they never see two.
    if (kind === 'update') await this.cancelNotices(userId, 'update');
    const notice = await this.prisma.userNotice.create({
      data: {
        userId,
        adminId,
        kind,
        title: input.title || null,
        body: input.body || null,
        reason: input.reason || null,
        strict: kind === 'update' && !!input.strict,
      },
      select: { id: true },
    });
    if (input.push && input.body) await this.push(userId, input.title, input.body);
    this.emit.toUser(userId, 'app.status', {});
    const action = ({ warning: 'warn', message: 'notify', update: 'ask_update' } as const)[kind];
    await this.log(adminId, action, userId, input.reason || input.body);
    return notice;
  }

  async cancelNotice(adminId: string, userId: string, noticeId: string): Promise<void> {
    const done = await this.prisma.userNotice.updateMany({
      where: { id: noticeId, userId, ackedAt: null, cancelledAt: null },
      data: { cancelledAt: new Date() },
    });
    if (!done.count) throw new NotFoundError('notice');
    this.emit.toUser(userId, 'app.status', {});
    await this.log(adminId, 'edit', userId, 'took back a notice');
  }

  /** A notification only: phone and bell, no dialog. */
  async sendNotification(
    adminId: string,
    userId: string,
    input: { title: string; body: string; entityType?: 'tournament' | 'post'; entityId?: string },
  ): Promise<void> {
    await this.mustBeOrdinary(userId);
    await this.push(userId, input.title, input.body, input.entityType, input.entityId);
    await this.log(adminId, 'notify', userId, input.title);
  }

  private push(
    userId: string,
    title: string | null | undefined,
    body: string,
    entityType: 'tournament' | 'post' | 'user' = 'user',
    entityId = userId,
  ) {
    return this.notifications.notify({
      recipientId: userId,
      type: 'admin_message',
      entityType,
      entityId,
      data: { title: title || 'PigeonFly', body },
    });
  }

  /** Suspend until a time, or block with no end. */
  async suspend(adminId: string, userId: string, s: SuspendInput): Promise<void> {
    await this.mustBeOrdinary(userId);
    await this.prisma.$transaction([
      this.prisma.userSuspension.updateMany({ where: { userId, liftedAt: null }, data: { liftedAt: new Date() } }),
      this.prisma.userSuspension.create({
        data: { userId, moderatorId: adminId, title: s.title || null, reason: s.message || null, suspendedUntil: s.until },
      }),
      this.prisma.user.update({
        where: { id: userId },
        data: { isSuspended: true, suspendedUntil: s.until, contentHidden: s.hideContent },
      }),
    ]);
    await this.sessions.refresh(userId);
    this.emit.toUser(userId, 'app.status', {});
    await this.log(adminId, s.until ? 'suspend' : 'block', userId, s.message);
  }

  async restore(adminId: string | null, userId: string): Promise<void> {
    await this.prisma.$transaction([
      this.prisma.userSuspension.updateMany({ where: { userId, liftedAt: null }, data: { liftedAt: new Date() } }),
      this.prisma.user.update({
        where: { id: userId },
        data: { isSuspended: false, suspendedUntil: null, contentHidden: false },
      }),
    ]);
    await this.sessions.refresh(userId);
    this.emit.toUser(userId, 'app.status', {});
    await this.log(adminId, 'unsuspend', userId, adminId ? undefined : 'the time was over');
  }

  /** Brings back people whose suspension is over, with their content. */
  async liftExpired(): Promise<number> {
    const over = await this.prisma.user.findMany({
      where: { isSuspended: true, suspendedUntil: { lte: new Date() } },
      select: { id: true },
    });
    for (const u of over) await this.restore(null, u.id);
    return over.length;
  }

  async signOutEverywhere(adminId: string, userId: string): Promise<void> {
    await this.mustBeOrdinary(userId);
    await this.prisma.userDevice.deleteMany({ where: { userId } });
    await this.sessions.revokeAll(userId);
    this.emit.toUser(userId, 'app.status', {});
    await this.log(adminId, 'sign_out', userId);
  }

  /** Soft (G9): the person and their content disappear, the rows stay. */
  async remove(adminId: string, userId: string, confirmUsername: string): Promise<void> {
    const u = await this.mustBeOrdinary(userId);
    if (u.username !== confirmUsername.trim().toLowerCase()) throw new ConflictError('The username does not match', 'username');
    await this.prisma.$transaction([
      this.prisma.user.update({ where: { id: userId }, data: { deletedAt: new Date(), contentHidden: true } }),
      this.prisma.userDevice.deleteMany({ where: { userId } }),
    ]);
    await this.sessions.revokeAll(userId);
    this.emit.toUser(userId, 'app.status', {});
    await this.log(adminId, 'delete', userId, u.username);
  }

  async edit(
    adminId: string,
    userId: string,
    data: { displayName?: string; username?: string; bio?: string | null; city?: string | null; photoUrl?: string | null },
  ): Promise<void> {
    await this.exists(userId);
    await this.prisma.user.update({ where: { id: userId }, data });
    await this.log(adminId, 'edit', userId, Object.keys(data).join(', '));
  }

  async addNote(adminId: string, userId: string, text: string) {
    await this.exists(userId);
    const n = await this.prisma.adminNote.create({ data: { userId, adminId, text } });
    return { id: n.id, text: n.text, created_at: iso(n.createdAt) };
  }

  async deleteNote(userId: string, noteId: string): Promise<void> {
    const done = await this.prisma.adminNote.deleteMany({ where: { id: noteId, userId } });
    if (!done.count) throw new NotFoundError('note');
  }

  // ---- helpers ----

  private async exists(id: string) {
    const u = await this.prisma.user.findFirst({
      where: { id, deletedAt: null },
      select: { username: true, role: true },
    });
    if (!u) throw new NotFoundError('user');
    return u;
  }

  /** An admin account can never be shut out from the panel, not even its own. */
  private async mustBeOrdinary(id: string) {
    const u = await this.exists(id);
    if (u.role === 'superadmin') throw new ForbiddenError('This is an admin account');
    return u;
  }

  private cancelNotices(userId: string, kind: NoticeKind) {
    return this.prisma.userNotice.updateMany({
      where: { userId, kind, ackedAt: null, cancelledAt: null },
      data: { cancelledAt: new Date() },
    });
  }

  private log(adminId: string | null, action: AdminActionType, userId: string, note?: string | null) {
    return this.prisma.adminActionLog.create({
      data: { adminId, action, targetType: 'user', targetId: userId, note: note || null },
    });
  }
}
