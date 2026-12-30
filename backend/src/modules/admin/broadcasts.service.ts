import { Injectable } from '@nestjs/common';
import { Broadcast, BroadcastKind, NoticeKind, Prisma } from '@prisma/client';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { EmitService } from '../../shared/socket/emit.service';
import { ConflictError, NotFoundError, UnprocessableError } from '../../shared/errors/common-errors';
import { NotificationsService } from '../notifications/notifications.service';

export const AUDIENCES = ['everyone', 'country', 'platform', 'inactive'] as const;
export interface Audience {
  who: (typeof AUDIENCES)[number];
  /** A country code, or android | ios. */
  value?: string;
}

export interface BroadcastInput {
  kind: BroadcastKind;
  title: string | null;
  body: string | null;
  strict: boolean;
  audience: Audience;
  opens: { type: 'tournament' | 'post' | 'link'; value: string } | null;
  sendAt: Date | null;
}

const BATCH = 100;
const AT_ONCE = 10;
/** A sending that said nothing for this long was cut off and is taken up again. */
const STUCK_MS = 5 * 60_000;
const INACTIVE_MS = 7 * 24 * 3600_000;

/** One notification or dialog for many people, now or later. */
@Injectable()
export class BroadcastsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
    private readonly emit: EmitService,
  ) {}

  /** People only: no bots, no admins, nobody who is shut out. */
  private people(a: Audience): Prisma.UserWhereInput {
    const base = { isBot: false, role: 'user' as const, deletedAt: null, isSuspended: false };
    switch (a.who) {
      case 'everyone':
        return base;
      case 'country':
        return { ...base, countryCode: a.value };
      case 'platform':
        return { ...base, devices: { some: { deviceType: a.value as 'android' | 'ios' } } };
      case 'inactive': {
        const since = new Date(Date.now() - INACTIVE_MS);
        return { ...base, OR: [{ lastActiveAt: { lt: since } }, { lastActiveAt: null, createdAt: { lt: since } }] };
      }
    }
  }

  async reach(a: Audience) {
    const where = this.people(a);
    const [people, phones] = await Promise.all([
      this.prisma.user.count({ where }),
      this.prisma.user.count({ where: { AND: [where, { devices: { some: { fcmToken: { not: null } } } }] } }),
    ]);
    return { people, phones };
  }

  async countries() {
    const rows = await this.prisma.user.groupBy({ by: ['countryCode'], where: this.people({ who: 'everyone' }), _count: true });
    return rows
      .flatMap((r) => (r.countryCode ? [{ code: r.countryCode, people: r._count }] : []))
      .sort((a, b) => b.people - a.people);
  }

  async list(offset: number, limit: number) {
    const [rows, total] = await Promise.all([
      this.prisma.broadcast.findMany({ orderBy: { createdAt: 'desc' }, skip: offset, take: limit }),
      this.prisma.broadcast.count(),
    ]);
    return {
      data: rows.map((b) => ({
        id: b.id,
        kind: b.kind,
        title: b.title,
        body: b.body,
        strict: b.strict,
        audience: b.audience,
        send_at: b.sendAt.toISOString(),
        sent_at: b.sentAt?.toISOString() ?? null,
        state: b.cancelledAt ? 'cancelled' : b.sentAt ? 'sent' : b.startedAt ? 'sending' : 'waiting',
        recipients: b.recipients,
      })),
      meta: { offset, limit, total, counts: {} },
    };
  }

  /** Written down only; the scheduler sends it when its time comes. */
  async create(adminId: string, input: BroadcastInput): Promise<{ id: string }> {
    await this.checkOpens(input.opens);
    const b = await this.prisma.broadcast.create({
      data: { adminId, ...this.content(input), audience: { ...input.audience }, sendAt: input.sendAt ?? new Date() },
      select: { id: true },
    });
    await this.prisma.adminActionLog.create({
      data: { adminId, action: 'broadcast', targetType: 'broadcast', targetId: b.id, note: describe(input) },
    });
    return b;
  }

  async cancel(adminId: string, id: string): Promise<void> {
    const done = await this.prisma.broadcast.updateMany({
      where: { id, startedAt: null, cancelledAt: null },
      data: { cancelledAt: new Date() },
    });
    if (!done.count) throw new ConflictError('It was already sent or cancelled');
    await this.prisma.adminActionLog.create({
      data: { adminId, action: 'edit', targetType: 'broadcast', targetId: id, note: 'Cancelled before it was sent' },
    });
  }

  /** The same thing to one person, to see it on a phone first. */
  async tryOn(username: string, input: BroadcastInput): Promise<void> {
    await this.checkOpens(input.opens);
    const u = await this.prisma.user.findFirst({
      where: { username: username.trim().toLowerCase().replace(/^@/, ''), deletedAt: null, isBot: false },
      select: { id: true },
    });
    if (!u) throw new NotFoundError('user');
    await this.deliver({ id: null, ...this.content(input) }, [u.id]);
  }

  /** Everything whose time has come. Safe to run again after a crash: nobody gets it twice. */
  async sendDue(): Promise<number> {
    let sent = 0;
    for (;;) {
      const due = await this.prisma.broadcast.findFirst({
        where: {
          sendAt: { lte: new Date() },
          sentAt: null,
          cancelledAt: null,
          OR: [{ startedAt: null }, { startedAt: { lt: new Date(Date.now() - STUCK_MS) } }],
        },
        orderBy: { sendAt: 'asc' },
      });
      if (!due) return sent;
      const mine = await this.prisma.broadcast.updateMany({
        where: { id: due.id, startedAt: due.startedAt, sentAt: null, cancelledAt: null },
        data: { startedAt: new Date() },
      });
      if (mine.count) sent += await this.send(due);
    }
  }

  private async send(b: Broadcast): Promise<number> {
    const where = this.people(b.audience as unknown as Audience);
    let after: string | undefined;
    let done = 0;
    for (;;) {
      const batch = await this.prisma.user.findMany({
        where,
        orderBy: { id: 'asc' },
        take: BATCH,
        ...(after ? { cursor: { id: after }, skip: 1 } : {}),
        select: { id: true },
      });
      if (!batch.length) break;
      const ids = batch.map((u) => u.id);
      const had = await this.alreadyHave(b, ids);
      await this.deliver(b, ids.filter((id) => !had.has(id)));
      done += ids.length;
      after = ids[ids.length - 1];
      // Also says "still working" to the check for cut off sendings.
      await this.prisma.broadcast.update({ where: { id: b.id }, data: { recipients: done, startedAt: new Date() } });
    }
    await this.prisma.broadcast.update({ where: { id: b.id }, data: { sentAt: new Date(), recipients: done } });
    return done;
  }

  private async alreadyHave(b: Broadcast, ids: string[]): Promise<Set<string>> {
    if (b.kind === 'notification') {
      const rows = await this.prisma.notification.findMany({
        where: { recipientId: { in: ids }, type: 'admin_message', data: { path: ['broadcast_id'], equals: b.id } },
        select: { recipientId: true },
      });
      return new Set(rows.map((r) => r.recipientId));
    }
    const rows = await this.prisma.userNotice.findMany({
      where: { userId: { in: ids }, reason: marker(b.id) },
      select: { userId: true },
    });
    return new Set(rows.map((r) => r.userId));
  }

  private async deliver(b: Content & { id: string | null }, ids: string[]): Promise<void> {
    if (!ids.length) return;
    if (b.kind === 'notification') {
      for (let i = 0; i < ids.length; i += AT_ONCE) {
        await Promise.all(
          ids.slice(i, i + AT_ONCE).map((id) =>
            this.notifications.notify({
              recipientId: id,
              type: 'admin_message',
              entityType: (b.entityType as 'tournament' | 'post' | null) ?? 'user',
              entityId: b.entityId ?? id,
              data: {
                title: b.title || 'PigeonFly',
                body: b.body ?? '',
                ...(b.linkUrl && { link_url: b.linkUrl }),
                ...(b.id && { broadcast_id: b.id }),
              },
            }),
          ),
        );
      }
      return;
    }
    const kind: NoticeKind = b.kind;
    // One open update request at a time.
    if (kind === 'update') {
      await this.prisma.userNotice.updateMany({
        where: { userId: { in: ids }, kind, ackedAt: null, cancelledAt: null },
        data: { cancelledAt: new Date() },
      });
    }
    await this.prisma.userNotice.createMany({
      data: ids.map((userId) => ({
        userId,
        kind,
        title: b.title,
        body: b.body,
        strict: kind === 'update' && b.strict,
        reason: b.id ? marker(b.id) : 'try',
      })),
    });
    for (const id of ids) this.emit.toUser(id, 'app.status', {});
  }

  private content(i: BroadcastInput): Content {
    if (i.kind !== 'update' && !i.body) throw new UnprocessableError('Write a message', { body: 'is empty' });
    const o = i.kind === 'notification' ? i.opens : null;
    return {
      kind: i.kind,
      title: i.title,
      body: i.body,
      strict: i.kind === 'update' && i.strict,
      entityType: o && o.type !== 'link' ? o.type : null,
      entityId: o && o.type !== 'link' ? o.value : null,
      linkUrl: o?.type === 'link' ? o.value : null,
    };
  }

  private async checkOpens(o: BroadcastInput['opens']): Promise<void> {
    if (!o || o.type === 'link') return;
    const where = { id: o.value, deletedAt: null };
    const found = await (o.type === 'post' ? this.prisma.post.count({ where }) : this.prisma.tournament.count({ where }));
    if (!found) throw new NotFoundError(o.type);
  }
}

type Content = Pick<Broadcast, 'kind' | 'title' | 'body' | 'strict' | 'entityType' | 'entityId' | 'linkUrl'>;
const KIND: Record<BroadcastKind, string> = { notification: 'Notification', message: 'Dialog', update: 'Update dialog' };
const describe = ({ kind, audience: a }: BroadcastInput) =>
  `${KIND[kind]}, ${{ everyone: 'everyone', country: `country ${a.value}`, platform: `${a.value} only`, inactive: 'not active for 7 days' }[a.who]}`;
const marker = (id: string) => `broadcast:${id}`;
