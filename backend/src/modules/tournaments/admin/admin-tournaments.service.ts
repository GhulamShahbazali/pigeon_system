import { Inject, Injectable } from '@nestjs/common';
import { AdminActionType, FlightChange, Prisma } from '@prisma/client';
import { PrismaService } from '../../../shared/prisma/prisma.service';
import { CacheService } from '../../../shared/cache/cache.service';
import { EmitService } from '../../../shared/socket/emit.service';
import { ConflictError, NotFoundError, UnprocessableError } from '../../../shared/errors/common-errors';
import { zonedToUtc } from '../../../shared/date/tz';
import { loftNumbers } from '../domain/loft-numbers';
import { standingsKey } from '../domain/read.use-cases';
import { getTodayInTimezone, tournamentPhase } from '../domain/tournament-phase';
import {
  AddParticipantInput,
  ITournamentRepository,
  TOURNAMENT_REPOSITORY,
  UpdateParticipantInput,
} from '../domain/tournament.repository';
import { minutesLate } from './result-checks';

export type TournamentFilter = 'all' | 'people' | 'bots' | 'running' | 'coming' | 'finished' | 'deleted';

export interface AdminTournamentPatch {
  title?: string;
  description?: string | null;
  rules?: string | null;
  coverUrl?: string | null;
  organizerContact?: string | null;
  pigeonCount?: number;
  endTime?: string;
  flyTime?: string;
  startDate?: string;
  numDays?: number;
  scheduleType?: 'every_day' | 'alternate_days';
}

/** One press on the tournament's page. */
const STATES = {
  end: { status: 'completed' },
  reopen: { status: 'active' },
  feature: { featuredAt: new Date(0) },
  unfeature: { featuredAt: null },
  hide: { hiddenAt: new Date(0), featuredAt: null },
  show: { hiddenAt: null },
  delete: { deletedAt: new Date(0), featuredAt: null },
  restore: { deletedAt: null },
} satisfies Partial<Record<AdminActionType, Prisma.TournamentUpdateInput>>;
export type TournamentAction = keyof typeof STATES;
export const TOURNAMENT_ACTIONS = Object.keys(STATES) as [TournamentAction, ...TournamentAction[]];

const ORGANIZER = {
  id: true,
  displayName: true,
  username: true,
  photoUrl: true,
  isBot: true,
  timezone: true,
  role: true,
} satisfies Prisma.UserSelect;

const HISTORY = 80;
const ymd = (d: Date) => d.toISOString().slice(0, 10);

function toOrganizer(o: Prisma.UserGetPayload<{ select: typeof ORGANIZER }>) {
  return {
    id: o.id,
    display_name: o.displayName,
    username: o.username,
    photo_url: o.photoUrl,
    is_bot: o.isBot,
    is_admin: o.role === 'superadmin',
  };
}

const LISTED = {
  organizer: { select: ORGANIZER },
  days: { select: { date: true }, orderBy: { dayNumber: 'asc' } },
  _count: { select: { participants: { where: { deletedAt: null } } } },
} satisfies Prisma.TournamentInclude;

function toRow(t: Prisma.TournamentGetPayload<{ include: typeof LISTED }>) {
  const now = getTodayInTimezone(t.organizer.timezone);
  return {
    id: t.id,
    title: t.title,
    cover_url: t.coverUrl,
    phase: tournamentPhase(t.status, t.days, now),
    start_date: ymd(t.startDate),
    num_days: t.numDays,
    days_flown: t.days.filter((d) => ymd(d.date) <= now).length,
    pigeon_count: t.pigeonCount,
    lofts: t._count.participants,
    like_count: t.likeCount,
    view_count: t.viewCount,
    is_featured: !!t.featuredAt,
    is_hidden: !!t.hiddenAt,
    is_deleted: !!t.deletedAt,
    organizer: toOrganizer(t.organizer),
  };
}
export type AdminTournamentRow = ReturnType<typeof toRow>;

function toChange(c: FlightChange, lofts: Map<string, string>, days: Map<string, number>) {
  return {
    id: c.id,
    action: c.action,
    participant_id: c.participantId,
    participant_name: lofts.get(c.participantId) ?? 'A removed loft',
    day_id: c.dayId,
    day_number: days.get(c.dayId) ?? null,
    pigeon_name: c.pigeonName,
    old_name: c.oldName,
    old_landing: c.oldLanding?.toISOString() ?? null,
    new_landing: c.newLanding?.toISOString() ?? null,
    by_admin: c.byAdmin,
    undone: !!c.undoneAt,
    at: c.createdAt.toISOString(),
  };
}

/** Any tournament, opened and corrected by the SuperAdmin (AD6, AD12). */
@Injectable()
export class AdminTournamentsService {
  constructor(
    private readonly prisma: PrismaService,
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly cache: CacheService,
    private readonly emit: EmitService,
  ) {}

  async list(o: { filter: TournamentFilter; q?: string; organizerId?: string; offset: number; limit: number }) {
    const today = new Date(`${getTodayInTimezone('Asia/Karachi')}T00:00:00Z`);
    const filters: Record<TournamentFilter, Prisma.TournamentWhereInput> = {
      all: {},
      people: { organizer: { isBot: false } },
      bots: { organizer: { isBot: true } },
      running: {
        status: 'active',
        AND: [{ days: { some: { date: { lte: today } } } }, { days: { some: { date: { gte: today } } } }],
      },
      coming: { status: 'active', days: { some: {}, every: { date: { gt: today } } } },
      finished: { OR: [{ status: 'completed' }, { days: { none: { date: { gte: today } } } }] },
      deleted: { deletedAt: { not: null } },
    };
    const contains = { contains: o.q, mode: 'insensitive' as const };
    const where = (f: TournamentFilter): Prisma.TournamentWhereInput => ({
      AND: [
        f === 'deleted' ? {} : { deletedAt: null },
        { organizer: { deletedAt: null } },
        o.organizerId ? { organizerId: o.organizerId } : {},
        filters[f],
        o.q ? { OR: [{ title: contains }, { organizer: { OR: [{ displayName: contains }, { username: contains }] } }] } : {},
      ],
    });
    const names = Object.keys(filters) as TournamentFilter[];
    const [rows, ...totals] = await Promise.all([
      this.prisma.tournament.findMany({
        where: where(o.filter),
        orderBy: [{ featuredAt: { sort: 'desc', nulls: 'last' } }, { createdAt: 'desc' }],
        skip: o.offset,
        take: o.limit,
        include: LISTED,
      }),
      ...names.map((f) => this.prisma.tournament.count({ where: where(f) })),
    ]);
    const counts = Object.fromEntries(names.map((f, i) => [f, totals[i]])) as Record<TournamentFilter, number>;
    return {
      data: rows.map(toRow),
      meta: { offset: o.offset, limit: o.limit, total: counts[o.filter], counts },
    };
  }

  /** These tournaments, deleted ones too. */
  async byIds(ids: string[]): Promise<Map<string, AdminTournamentRow>> {
    if (!ids.length) return new Map();
    const rows = await this.prisma.tournament.findMany({ where: { id: { in: ids } }, include: LISTED });
    return new Map(rows.map((t) => [t.id, toRow(t)]));
  }

  async detail(id: string) {
    const t = await this.prisma.tournament.findUnique({
      where: { id },
      include: {
        organizer: { select: ORGANIZER },
        days: { orderBy: { dayNumber: 'asc' } },
        participants: true,
      },
    });
    if (!t) throw new NotFoundError('tournament');
    const [flights, changes, actions] = await Promise.all([
      this.prisma.pigeonFlight.findMany({
        where: { tournamentId: id },
        orderBy: { createdAt: 'desc' },
        select: { id: true, participantId: true, dayId: true, pigeonName: true, landingTime: true, durationSeconds: true, createdAt: true },
      }),
      this.prisma.flightChange.findMany({ where: { tournamentId: id }, orderBy: { createdAt: 'desc' }, take: 200 }),
      this.prisma.adminActionLog.findMany({
        where: { targetType: 'tournament', targetId: id },
        orderBy: { createdAt: 'desc' },
        take: HISTORY,
      }),
    ]);
    const lofts = new Map(t.participants.map((p) => [p.id, p.name]));
    const numbers = loftNumbers(t.participants);
    const days = new Map(t.days.map((d) => [d.id, d.dayNumber]));
    const inIt = t.participants.filter((p) => !p.deletedAt);
    const addedByAdmin = new Set(changes.filter((c) => c.action === 'add').map((c) => c.flightId));
    // Bots write several landings at once after the server slept; that is not a person cheating.
    const late = t.organizer.isBot
      ? []
      : flights
          .filter((f) => lofts.has(f.participantId) && !addedByAdmin.has(f.id))
          .map((f) => ({ f, minutes: minutesLate(f.landingTime, f.createdAt) }))
          .filter((x) => x.minutes > 0);
    const suspicious = changes.filter((c) => !c.byAdmin && !c.undoneAt);

    const perDay = new Map<string, { seconds: number; landed: number }>();
    for (const f of flights) {
      const key = `${f.participantId}|${f.dayId}`;
      const now = perDay.get(key) ?? { seconds: 0, landed: 0 };
      perDay.set(key, { seconds: now.seconds + f.durationSeconds, landed: now.landed + 1 });
    }
    const toCheck = (participantId: string, dayId?: string) => {
      const here = (x: { participantId: string; dayId: string }) =>
        x.participantId === participantId && (!dayId || x.dayId === dayId);
      return late.filter((x) => here(x.f)).length + suspicious.filter(here).length;
    };

    // One entry for a loft's whole day, not one for every pigeon.
    const flownDays = new Map<string, typeof flights>();
    for (const f of flights) {
      const key = `${f.participantId}|${f.dayId}`;
      flownDays.set(key, [...(flownDays.get(key) ?? []), f]);
    }
    const loftOf = new Map(t.participants.map((p) => [p.id, p]));
    const plain = (type: string, at: Date, text: string | null) => ({ type, at, text, loft_day: null });
    const history = [
      plain('created', t.createdAt, null),
      ...t.participants.map((p) => plain('joined', p.createdAt, p.name)),
      ...[...flownDays.values()].map((own) => {
        const pigeons = [...own].sort((x, y) => x.landingTime.getTime() - y.landingTime.getTime());
        const loft = loftOf.get(own[0].participantId);
        return {
          type: 'home',
          at: pigeons[pigeons.length - 1].landingTime,
          text: null,
          loft_day: {
            name: loft?.name ?? 'A removed loft',
            photo_url: loft?.photoUrl ?? null,
            is_removed: !loft || !!loft.deletedAt,
            day_number: days.get(own[0].dayId) ?? null,
            total_seconds: own.reduce((sum, f) => sum + f.durationSeconds, 0),
            pigeons: pigeons.map((f) => ({
              name: f.pigeonName,
              landing_time: f.landingTime.toISOString(),
              duration_seconds: f.durationSeconds,
            })),
          },
        };
      }),
      ...suspicious.map((c) =>
        plain(
          c.action === 'delete' ? 'landing_deleted' : 'landing_changed',
          c.createdAt,
          `${c.pigeonName}, ${lofts.get(c.participantId) ?? 'a removed loft'}`,
        ),
      ),
      ...actions.map((a) => plain(`admin_${a.action}`, a.createdAt, a.note)),
    ]
      .sort((a, b) => b.at.getTime() - a.at.getTime())
      .slice(0, HISTORY)
      .map((h) => ({ ...h, at: h.at.toISOString() }));

    const today = getTodayInTimezone(t.organizer.timezone);
    return {
      id: t.id,
      title: t.title,
      description: t.description,
      rules: t.rules,
      cover_url: t.coverUrl,
      organizer_contact: t.organizerContact,
      schedule_type: t.scheduleType,
      num_days: t.numDays,
      pigeon_count: t.pigeonCount,
      fly_time: t.flyTime,
      end_time: t.endTime,
      start_date: ymd(t.startDate),
      timezone: t.organizer.timezone,
      phase: tournamentPhase(t.status, t.days, today),
      is_ended: t.status === 'completed',
      is_featured: !!t.featuredAt,
      is_hidden: !!t.hiddenAt,
      is_deleted: !!t.deletedAt,
      has_results: flights.length > 0,
      like_count: t.likeCount,
      view_count: t.viewCount,
      follower_count: t.followerCount,
      created_at: t.createdAt.toISOString(),
      organizer: toOrganizer(t.organizer),
      days: t.days.map((d) => ({
        id: d.id,
        day_number: d.dayNumber,
        date: ymd(d.date),
        state: ymd(d.date) === today ? 'today' : ymd(d.date) < today ? 'past' : 'coming',
      })),
      participants: inIt
        .sort((a, b) => (b.overallAvgSeconds ?? -1) - (a.overallAvgSeconds ?? -1) || a.name.localeCompare(b.name))
        .map((p) => ({
          id: p.id,
          loft_number: numbers.get(p.id),
          name: p.name,
          photo_url: p.photoUrl,
          contact_no: p.contactNo,
          phone: p.phone,
          address: p.address,
          total_seconds: p.overallAvgSeconds,
          landed: p.overallReturnedCount,
          to_check: toCheck(p.id),
          days: t.days
            .filter((d) => perDay.has(`${p.id}|${d.id}`))
            .map((d) => ({
              day_id: d.id,
              total_seconds: perDay.get(`${p.id}|${d.id}`)!.seconds,
              landed: perDay.get(`${p.id}|${d.id}`)!.landed,
              to_check: toCheck(p.id, d.id),
            })),
        })),
      late: late.slice(0, 50).map(({ f, minutes }) => ({
        flight_id: f.id,
        participant_name: lofts.get(f.participantId)!,
        day_number: days.get(f.dayId)!,
        pigeon_name: f.pigeonName,
        landing_time: f.landingTime.toISOString(),
        written_at: f.createdAt.toISOString(),
        minutes_late: minutes,
      })),
      changes: suspicious.slice(0, 50).map((c) => toChange(c, lofts, days)),
      history,
    };
  }

  /** Every landing of one day, with when it was written and what it was before. */
  async day(id: string, dayId: string) {
    const [day, flights, changes] = await Promise.all([
      this.prisma.tournamentDay.findFirst({
        where: { id: dayId, tournamentId: id },
        select: { tournament: { select: { organizer: { select: { isBot: true } } } } },
      }),
      this.prisma.pigeonFlight.findMany({
        where: { tournamentId: id, dayId },
        orderBy: { durationSeconds: 'desc' },
      }),
      this.prisma.flightChange.findMany({
        where: { tournamentId: id, dayId },
        orderBy: { createdAt: 'asc' },
      }),
    ]);
    if (!day) throw new NotFoundError('day');
    return flights.map((f) => {
      const mine = changes.filter((c) => c.flightId === f.id);
      const added = mine.find((c) => c.action === 'add');
      const first = mine.find((c) => c.action === 'edit' && c.oldLanding?.getTime() !== c.newLanding?.getTime());
      return {
        id: f.id,
        participant_id: f.participantId,
        pigeon_name: f.pigeonName,
        landing_time: f.landingTime.toISOString(),
        duration_seconds: f.durationSeconds,
        written_at: f.createdAt.toISOString(),
        by_admin: !!added,
        minutes_late: added || day.tournament.organizer.isBot ? 0 : minutesLate(f.landingTime, f.createdAt),
        changed_from: first && first.oldLanding!.getTime() !== f.landingTime.getTime() ? first.oldLanding!.toISOString() : null,
      };
    });
  }

  async edit(adminId: string, id: string, patch: AdminTournamentPatch): Promise<void> {
    const t = await this.open(id);
    const { flyTime, startDate, numDays, scheduleType, ...plain } = patch;
    const next = {
      flyTime: flyTime ?? t.flyTime,
      startDate: startDate ?? ymd(t.startDate),
      numDays: numDays ?? t.numDays,
      scheduleType: scheduleType ?? t.scheduleType,
    };
    const moved = next.startDate !== ymd(t.startDate) || next.scheduleType !== t.scheduleType;
    const newDays = next.numDays !== t.numDays;
    const newFly = next.flyTime !== t.flyTime;
    const flown = await this.prisma.pigeonFlight.groupBy({
      by: ['participantId', 'dayId'],
      where: { tournamentId: id },
      _count: { _all: true },
    });

    if (patch.pigeonCount !== undefined) {
      const most = Math.max(0, ...flown.map((f) => f._count._all));
      if (patch.pigeonCount < most) {
        throw new UnprocessableError(`A loft already has ${most} pigeons on one day`, { pigeon_count: `at least ${most}` });
      }
    }
    if (flown.length > 0) {
      if (moved) {
        throw new UnprocessableError('The dates cannot move after landings were written. Delete the landings first.', {
          start_date: 'has landings',
        });
      }
      if (newDays) await this.repo.changeNumDays(id, next.numDays);
      if (newFly) await this.repo.changeFlyTime(id, next.flyTime);
    }
    await this.repo.update(id, {
      title: plain.title,
      pigeonCount: plain.pigeonCount,
      endTime: plain.endTime,
      regenerateDays: flown.length === 0 && (moved || newDays || newFly),
      ...next,
    });
    await this.prisma.tournament.update({
      where: { id },
      data: {
        description: plain.description,
        rules: plain.rules,
        coverUrl: plain.coverUrl,
        organizerContact: plain.organizerContact,
      },
    });

    const before: Record<string, unknown> = { ...t, startDate: ymd(t.startDate) };
    const changed = Object.entries(patch).filter(([k, v]) => v !== undefined && (v ?? null) !== (before[k] ?? null));
    if (changed.length) {
      const say = (k: string) => k.replace(/[A-Z]/g, (c) => ` ${c.toLowerCase()}`);
      await this.log(adminId, 'edit', id, `Changed ${changed.map(([k]) => say(k)).join(', ')}`);
    }
    await this.publish(id);
  }

  async act(adminId: string, id: string, action: TournamentAction, note?: string): Promise<void> {
    const data: Prisma.TournamentUpdateInput = { ...STATES[action] };
    if (action === 'feature') data.featuredAt = new Date();
    if (action === 'hide') data.hiddenAt = new Date();
    if (action === 'delete') data.deletedAt = new Date();
    const done = await this.prisma.tournament.updateMany({
      where: { id, deletedAt: action === 'restore' ? { not: null } : null },
      data: data as Prisma.TournamentUpdateManyMutationInput,
    });
    if (!done.count) throw new NotFoundError('tournament');
    if (action === 'delete') {
      await this.prisma.report.updateMany({
        where: { targetType: 'tournament', targetId: id, status: 'open' },
        data: { status: 'actioned' },
      });
    }
    await this.log(adminId, action, id, note);
    await this.publish(id);
  }

  // ---- lofts ----

  async addLoft(adminId: string, input: AddParticipantInput): Promise<{ id: string }> {
    await this.open(input.tournamentId);
    const p = await this.repo.addParticipant(input);
    await this.log(adminId, 'add', input.tournamentId, `Added the loft ${input.name}`);
    await this.publish(input.tournamentId);
    return { id: p.id };
  }

  async editLoft(adminId: string, id: string, pid: string, input: UpdateParticipantInput): Promise<void> {
    await this.open(id);
    const loft = await this.loft(id, pid);
    await this.repo.updateParticipant(id, pid, input);
    await this.log(adminId, 'edit', id, `Edited the loft ${input.name ?? loft.name}`);
    await this.publish(id);
  }

  async removeLoft(adminId: string, id: string, pid: string): Promise<void> {
    await this.open(id);
    const loft = await this.loft(id, pid);
    await this.repo.removeParticipant(id, pid);
    await this.log(adminId, 'remove', id, `Removed the loft ${loft.name}`);
    await this.publish(id);
  }

  // ---- landings ----

  /** [time] is HH:MM on the clock of the tournament. */
  async addLanding(adminId: string, id: string, pid: string, o: { dayId: string; pigeonName: string; time: string }) {
    await this.open(id);
    const loft = await this.loft(id, pid);
    const flight = await this.repo.recordFlight({
      tournamentId: id,
      participantId: pid,
      dayId: o.dayId,
      pigeonName: o.pigeonName,
      landingTime: await this.at(id, o.dayId, o.time),
      by: { id: adminId, admin: true },
    });
    await this.log(adminId, 'add', id, `Added ${o.pigeonName} at ${o.time}, ${loft.name}`);
    await this.publish(id);
    return { id: flight.id as string };
  }

  async editLanding(adminId: string, id: string, pid: string, fid: string, o: { pigeonName?: string; time?: string }) {
    await this.open(id);
    const loft = await this.loft(id, pid);
    const flight = await this.prisma.pigeonFlight.findFirst({ where: { id: fid, tournamentId: id, participantId: pid } });
    if (!flight) throw new NotFoundError('flight');
    await this.repo.updateFlight({
      tournamentId: id,
      participantId: pid,
      flightId: fid,
      pigeonName: o.pigeonName,
      landingTime: o.time ? await this.at(id, flight.dayId, o.time) : undefined,
      by: { id: adminId, admin: true },
    });
    await this.log(adminId, 'edit', id, `Changed ${o.pigeonName ?? flight.pigeonName}${o.time ? ` to ${o.time}` : ''}, ${loft.name}`);
    await this.publish(id);
  }

  async deleteLanding(adminId: string, id: string, pid: string, fid: string): Promise<void> {
    await this.open(id);
    const loft = await this.loft(id, pid);
    const flight = await this.prisma.pigeonFlight.findUnique({ where: { id: fid }, select: { pigeonName: true } });
    await this.repo.deleteFlight(id, pid, fid, { id: adminId, admin: true });
    await this.log(adminId, 'delete', id, `Deleted ${flight?.pigeonName}, ${loft.name}`);
    await this.publish(id);
  }

  /** Puts a landing the organizer changed or deleted back as it was. */
  async undo(adminId: string, id: string, changeId: string): Promise<void> {
    await this.open(id);
    const c = await this.prisma.flightChange.findFirst({ where: { id: changeId, tournamentId: id, undoneAt: null } });
    if (!c || c.action === 'add' || !c.oldLanding) throw new NotFoundError('change');
    const by = { id: adminId, admin: true };
    const flight = await this.prisma.pigeonFlight.findUnique({ where: { id: c.flightId }, select: { id: true } });
    const old = { pigeonName: c.oldName ?? c.pigeonName, landingTime: c.oldLanding };
    const where = { tournamentId: id, participantId: c.participantId };
    if (flight) await this.repo.updateFlight({ ...where, flightId: flight.id, ...old, by });
    else if (c.action === 'delete') await this.repo.recordFlight({ ...where, dayId: c.dayId, ...old, by });
    else throw new ConflictError('This landing was deleted later. Put that change back first.');
    await this.prisma.flightChange.update({ where: { id: changeId }, data: { undoneAt: new Date() } });
    await this.log(adminId, 'restore', id, `Put ${old.pigeonName} back as it was`);
    await this.publish(id);
  }

  // ---- helpers ----

  private async open(id: string) {
    const t = await this.prisma.tournament.findFirst({ where: { id, deletedAt: null } });
    if (!t) throw new NotFoundError('tournament');
    return t;
  }

  private async loft(id: string, pid: string) {
    const p = await this.prisma.tournamentParticipant.findFirst({
      where: { id: pid, tournamentId: id, deletedAt: null },
      select: { name: true },
    });
    if (!p) throw new NotFoundError('participant');
    return p;
  }

  private async at(id: string, dayId: string, time: string): Promise<Date> {
    const day = await this.prisma.tournamentDay.findFirst({
      where: { id: dayId, tournamentId: id },
      select: { date: true, tournament: { select: { organizer: { select: { timezone: true } } } } },
    });
    if (!day) throw new NotFoundError('day');
    return zonedToUtc(ymd(day.date), time, day.tournament.organizer.timezone);
  }

  private log(adminId: string, action: AdminActionType, id: string, note?: string) {
    return this.prisma.adminActionLog.create({
      data: { adminId, action, targetType: 'tournament', targetId: id, note },
    });
  }

  /** Open apps show the correction at once. */
  private async publish(id: string): Promise<void> {
    const standings = await this.repo.standings(id);
    await this.cache.set(standingsKey(id), standings, 20);
    this.emit.toRoom(`tournament:${id}`, 'tournament.update', { tournament_id: id, standings });
  }
}
