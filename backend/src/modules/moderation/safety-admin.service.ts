import { Injectable } from '@nestjs/common';
import { Prisma, Report, ReportReason, ReportStatus, ReportTargetType, SafetyFlag, SafetyKind, SafetyStep } from '@prisma/client';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { EmitService } from '../../shared/socket/emit.service';
import { ConflictError, NotFoundError, UnprocessableError } from '../../shared/errors/common-errors';
import { suspendedNow } from '../../shared/auth/suspension';
import { AdminTournamentsService } from '../tournaments/admin/admin-tournaments.service';
import { SafetyConfigService } from '../safety/safety-config.service';
import { nextStep, STEP_DAYS } from '../safety/safety-ladder';
import { AdminPostsService } from './admin-posts.service';
import { AdminUsersService } from './admin-users.service';
import { safetyText } from './safety-texts';

export const SAFETY_TABS = ['waiting', 'auto', 'reported', 'settled'] as const;
export type SafetyTab = (typeof SAFETY_TABS)[number];
export const SAFETY_ACTIONS = ['remove', 'warn', 'block', 'ok', 'undo'] as const;
export type SafetyAction = (typeof SAFETY_ACTIONS)[number];

const MOST = 500;
const DAY_MS = 24 * 3600 * 1000;
const PERSON = {
  id: true,
  displayName: true,
  username: true,
  photoUrl: true,
  strikes: true,
  role: true,
  languageCode: true,
  isSuspended: true,
  suspendedUntil: true,
  deletedAt: true,
} satisfies Prisma.UserSelect;
type Person = Prisma.UserGetPayload<{ select: typeof PERSON }>;

const REASON_KIND: Record<ReportReason, SafetyKind> = {
  betting: 'betting',
  cheating: 'result',
  abuse: 'abuse',
  inappropriate: 'word',
  spam: 'flood',
  other: 'word',
};

/** One thing to decide: a flag, or all reports about the same thing. */
interface Case {
  id: string;
  /** The rows behind it. */
  rows: string[];
  source: 'auto' | 'people';
  kind: SafetyKind;
  targetType: ReportTargetType;
  targetId: string;
  userId: string | null;
  at: Date;
  count: number;
  status: ReportStatus;
  text: string | null;
  data: any;
  reasons: ReportReason[];
  notes: string[];
}

const fromFlag = (f: SafetyFlag): Case => ({
  id: `flag:${f.id}`,
  rows: [f.id],
  source: 'auto',
  kind: f.kind,
  targetType: f.targetType,
  targetId: f.targetId,
  userId: f.userId,
  at: f.updatedAt,
  count: f.count,
  status: f.status,
  text: f.text,
  data: f.data,
  reasons: [],
  notes: [],
});

function fromReports(rows: Report[]): Case[] {
  const groups = new Map<string, Report[]>();
  for (const r of rows) {
    const key = `${r.targetType}:${r.targetId}`;
    groups.set(key, [...(groups.get(key) ?? []), r]);
  }
  return [...groups].map(([key, g]) => {
    const reasons = [...new Set(g.map((r) => r.reason))];
    return {
      id: `report:${key}`,
      rows: g.map((r) => r.id),
      source: 'people',
      kind: REASON_KIND[reasons[0]],
      targetType: g[0].targetType,
      targetId: g[0].targetId,
      userId: null,
      at: g[0].createdAt,
      count: new Set(g.map((r) => r.reporterId)).size,
      status: g[0].status,
      text: null,
      data: null,
      reasons,
      notes: g.flatMap((r) => (r.note ? [r.note] : [])).slice(0, 5),
    };
  });
}

/** What the rules caught, what people reported, and the decision about each. */
@Injectable()
export class SafetyAdminService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly config: SafetyConfigService,
    private readonly users: AdminUsersService,
    private readonly posts: AdminPostsService,
    private readonly tournaments: AdminTournamentsService,
    private readonly emit: EmitService,
  ) {}

  /** One open report per person and thing: again only changes the reason. */
  async report(
    reporterId: string,
    r: { targetType: ReportTargetType; targetId: string; reason: ReportReason; note?: string },
  ): Promise<void> {
    const { targetType, targetId, reason, note } = r;
    if (targetType === 'message') {
      const theirs = await this.prisma.message.count({
        where: { id: targetId, conversation: { participants: { some: { userId: reporterId } } } },
      });
      if (!theirs) throw new NotFoundError('message');
    }
    const again = await this.prisma.report.updateMany({
      where: { reporterId, targetType, targetId, status: 'open' },
      data: { reason, note },
    });
    if (!again.count) await this.prisma.report.create({ data: { reporterId, targetType, targetId, reason, note } });
  }

  async counts() {
    const [flags, reports] = await Promise.all([
      this.prisma.safetyFlag.count({ where: { status: 'open' } }),
      this.prisma.report.findMany({ where: { status: 'open' }, distinct: ['targetType', 'targetId'], select: { id: true } }),
    ]);
    return { waiting: flags + reports.length, auto: flags, reported: reports.length };
  }

  async list(tab: SafetyTab, offset: number, limit: number) {
    const status = tab === 'settled' ? { not: 'open' as const } : ('open' as const);
    const page = { where: { status }, take: MOST };
    const [flags, reports, counts, config] = await Promise.all([
      tab === 'reported' ? [] : this.prisma.safetyFlag.findMany({ ...page, orderBy: { updatedAt: 'desc' } }),
      tab === 'auto' ? [] : this.prisma.report.findMany({ ...page, orderBy: { createdAt: 'desc' } }),
      this.counts(),
      this.config.get(),
    ]);
    const all = [...flags.map(fromFlag), ...fromReports(reports)].sort((a, b) => b.at.getTime() - a.at.getTime());
    const cases = all.slice(offset, offset + limit);
    const found = await this.targets(cases);
    return {
      data: cases.map((c) => {
        const t = found(c);
        const u = t.user;
        return {
          id: c.id,
          source: c.source,
          kind: c.kind,
          reasons: c.reasons,
          notes: c.notes,
          count: c.count,
          at: c.at.toISOString(),
          status: c.status,
          target_type: c.targetType,
          target_id: c.targetId,
          title: t.title,
          text: t.text ?? c.text,
          image_url: t.image,
          is_hidden: t.hidden,
          is_gone: t.gone,
          tournament_id: c.targetType === 'tournament' ? c.targetId : null,
          detail: t.detail,
          user: u && {
            id: u.id,
            display_name: u.displayName,
            username: u.username,
            photo_url: u.photoUrl,
            strikes: u.strikes,
            state: !suspendedNow(u) ? 'active' : u.suspendedUntil ? 'suspended' : 'blocked',
          },
          next_step: nextStep(config, u?.strikes ?? 0),
        };
      }),
      meta: { offset, limit, total: tab === 'settled' ? all.length : counts[tab], counts, ask_before_block: config.askBeforeBlock },
    };
  }

  /**
   * [block]: the answer to "Block this person?" when their next step is a block.
   * Returns what happened to the person.
   */
  async act(
    adminId: string,
    id: string,
    action: SafetyAction,
    block: boolean,
  ): Promise<{ step: SafetyStep; applied: boolean }> {
    const c = await this.open(id);
    const target = (await this.targets([c]))(c);
    // Taken first, so that a second click cannot count a second strike.
    await this.settle(c, action === 'ok' ? 'dismissed' : 'actioned');
    try {
      return await this.decide(adminId, c, target, action, block);
    } catch (e) {
      await this.settle(c, 'open');
      throw e;
    }
  }

  private async decide(adminId: string, c: Case, t: Target, action: SafetyAction, block: boolean) {
    const nothing = { step: 'nothing' as const, applied: true };
    switch (action) {
      case 'ok':
        if (t.hidden && !t.gone && c.source === 'auto') await this.show(adminId, c);
        await this.log(adminId, 'settle', c.targetType, c.targetId, 'nothing wrong');
        return nothing;
      case 'undo':
        if (c.data?.what !== 'changed') throw new UnprocessableError('There is no old time to put back');
        await this.tournaments.undo(adminId, c.targetId, c.data.change_id);
        return nothing;
      case 'warn':
        return this.punish(adminId, c, t.user, 'warn', true);
      case 'block':
        await this.takeDown(adminId, c, t);
        return this.punish(adminId, c, t.user, 'block', true);
      case 'remove': {
        if (c.targetType === 'user') throw new UnprocessableError('There is nothing to remove');
        await this.takeDown(adminId, c, t);
        const config = await this.config.get();
        const step = nextStep(config, t.user?.strikes ?? 0);
        return this.punish(adminId, c, t.user, step, step !== 'block' || !config.askBeforeBlock || block);
      }
    }
  }

  /** Counts a strike and does [step]; a longer suspension than the new one stays. */
  private async punish(adminId: string, c: Case, u: Person | null, step: SafetyStep, apply: boolean) {
    if (!u || u.deletedAt || u.role === 'superadmin') return { step: 'nothing' as const, applied: false };
    await this.prisma.user.update({ where: { id: u.id }, data: { strikes: { increment: 1 } } });
    if (!apply) return { step, applied: false };
    if (step === 'warn') {
      const body = safetyText(c.kind, u.languageCode, true);
      await this.users.sendNotice(adminId, u.id, 'warning', { body, reason: c.kind, push: true });
    } else if (step !== 'nothing') {
      const days = STEP_DAYS[step];
      const until = days ? new Date(Date.now() + days * DAY_MS) : null;
      const already = suspendedNow(u) && (!u.suspendedUntil || (until && u.suspendedUntil >= until));
      if (!already) {
        const message = safetyText(c.kind, u.languageCode, false);
        await this.users.suspend(adminId, u.id, { message, until, hideContent: step === 'block' });
      }
    }
    return { step, applied: true };
  }

  private async show(adminId: string, c: Case): Promise<void> {
    if (c.targetType === 'post') await this.posts.act(adminId, c.targetId, 'show');
    if (c.targetType === 'tournament') await this.tournaments.act(adminId, c.targetId, 'show');
  }

  private async takeDown(adminId: string, c: Case, t: Target): Promise<void> {
    if (t.gone || c.targetType === 'user') return;
    // Whatever else was open about it is over too.
    await this.prisma.safetyFlag.updateMany({
      where: { targetType: c.targetType, targetId: c.targetId, status: 'open' },
      data: { status: 'actioned', settledAt: new Date() },
    });
    if (c.targetType === 'post') return this.posts.act(adminId, c.targetId, 'remove');
    if (c.targetType === 'tournament') return this.tournaments.act(adminId, c.targetId, 'delete');
    const where = { id: c.targetId };
    if (c.targetType === 'message') {
      const m = await this.prisma.message.update({ where, data: { deletedAt: new Date() } });
      this.emit.toRoom(`chat:${m.conversationId}`, 'message.deleted', { message_id: m.id });
    } else {
      await this.prisma.personalRecord.update({ where, data: { deletedAt: new Date() } });
    }
    await this.log(adminId, 'remove', c.targetType, c.targetId);
  }

  private async open(id: string): Promise<Case> {
    const [source, a, b] = id.split(':');
    if (source === 'flag') {
      const f = await this.prisma.safetyFlag.findUnique({ where: { id: a } });
      if (!f) throw new NotFoundError('case');
      if (f.status !== 'open') throw new ConflictError('This was already settled');
      return fromFlag(f);
    }
    const rows = await this.prisma.report.findMany({
      where: { targetType: a as ReportTargetType, targetId: b, status: 'open' },
      orderBy: { createdAt: 'desc' },
    });
    if (!rows.length) throw new ConflictError('This was already settled');
    return fromReports(rows)[0];
  }

  private async settle(c: Case, status: ReportStatus): Promise<void> {
    const where = { id: { in: c.rows }, status: status === 'open' ? { not: 'open' as const } : ('open' as const) };
    const settledAt = status === 'open' ? null : new Date();
    const done =
      c.source === 'auto'
        ? await this.prisma.safetyFlag.updateMany({ where, data: { status, settledAt } })
        : await this.prisma.report.updateMany({ where, data: { status } });
    if (!done.count && status !== 'open') throw new ConflictError('This was already settled');
  }

  private log(adminId: string, action: 'settle' | 'remove', targetType: string, targetId: string, note?: string) {
    return this.prisma.adminActionLog.create({ data: { adminId, action, targetType, targetId, note } });
  }

  /** What each case is about, read in one go. */
  private async targets(cases: Case[]): Promise<(c: Case) => Target> {
    const ids = (t: ReportTargetType) => ({ id: { in: cases.filter((c) => c.targetType === t).map((c) => c.targetId) } });
    const changeIds = cases.flatMap((c) => (c.data?.change_id ? [c.data.change_id as string] : []));
    const [posts, tours, messages, records, changes] = await Promise.all([
      this.prisma.post.findMany({ where: ids('post') }),
      this.prisma.tournament.findMany({ where: ids('tournament') }),
      this.prisma.message.findMany({ where: ids('message'), include: { media: true } }),
      this.prisma.personalRecord.findMany({ where: ids('record') }),
      this.prisma.flightChange.findMany({ where: { id: { in: changeIds } } }),
    ]);
    const [lofts, days] = await Promise.all([
      this.prisma.tournamentParticipant.findMany({
        where: { id: { in: changes.map((c) => c.participantId) } },
        select: { id: true, name: true },
      }),
      this.prisma.tournamentDay.findMany({
        where: { id: { in: changes.map((c) => c.dayId) } },
        select: { id: true, dayNumber: true },
      }),
    ]);
    const people = await this.prisma.user.findMany({
      where: {
        id: {
          in: [
            ...posts.map((p) => p.authorId),
            ...tours.map((t) => t.organizerId),
            ...messages.map((m) => m.senderId),
            ...records.map((r) => r.userId),
            ...cases.flatMap((c) => [c.userId ?? '', c.targetType === 'user' ? c.targetId : '', ...(c.data?.people ?? [])]),
          ].filter(Boolean),
        },
      },
      select: { ...PERSON, timezone: true },
    });
    const by = <T extends { id: string }>(rows: T[]) => new Map(rows.map((r) => [r.id, r]));
    const [post, tour, message, record, change, person, loft, day] = [
      by(posts), by(tours), by(messages), by(records), by(changes), by(people), by(lofts), by(days),
    ];
    const none: Target = { user: null, title: null, text: null, image: null, hidden: false, gone: true, detail: null };

    return (c) => {
      switch (c.targetType) {
        case 'post': {
          const p = post.get(c.targetId);
          if (!p) return none;
          const hidden = !!p.hiddenUntil && p.hiddenUntil > new Date();
          return { ...none, user: person.get(p.authorId) ?? null, text: p.content, image: p.imageUrl, hidden, gone: !!p.deletedAt };
        }
        case 'tournament': {
          const t = tour.get(c.targetId);
          if (!t) return none;
          const user = person.get(t.organizerId) ?? null;
          const ch = c.data?.change_id ? change.get(c.data.change_id) : undefined;
          return {
            ...none,
            user,
            title: t.title,
            image: t.coverUrl,
            hidden: !!t.hiddenAt,
            gone: !!t.deletedAt,
            detail: c.data && {
              ...c.data,
              ...(ch && {
                loft: loft.get(ch.participantId)?.name ?? null,
                pigeon: ch.pigeonName,
                day: day.get(ch.dayId)?.dayNumber ?? null,
                old: ch.oldLanding,
                new: ch.newLanding,
                timezone: user?.timezone ?? 'Asia/Karachi',
                undone: !!ch.undoneAt,
              }),
            },
          };
        }
        case 'message': {
          const m = message.get(c.targetId);
          if (!m) return none;
          const text = m.body ?? (m.media ? `(${m.media.kind} message)` : null);
          const image = m.media?.kind === 'image' ? m.media.url : null;
          return { ...none, user: person.get(m.senderId) ?? null, text, image, gone: !!m.deletedAt };
        }
        case 'record': {
          const r = record.get(c.targetId);
          if (!r) return none;
          return { ...none, user: person.get(r.userId) ?? null, title: `${r.returnedCount} of ${r.totalPigeons} home`, gone: !!r.deletedAt };
        }
        case 'user': {
          const user = person.get(c.userId ?? c.targetId) ?? null;
          const accounts = (c.data?.people as string[] | undefined)?.flatMap((id) => {
            const p = person.get(id);
            return p ? [{ id: p.id, display_name: p.displayName, username: p.username }] : [];
          });
          return { ...none, user, gone: !user || !!user.deletedAt, detail: c.data && { ...c.data, people: accounts } };
        }
      }
    };
  }
}

interface Target {
  user: (Person & { timezone: string | null }) | null;
  title: string | null;
  text: string | null;
  image: string | null;
  hidden: boolean;
  gone: boolean;
  detail: Record<string, unknown> | null;
}
