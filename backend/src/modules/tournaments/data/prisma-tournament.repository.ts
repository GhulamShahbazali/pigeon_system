import { Injectable } from '@nestjs/common';
import { PigeonFlight, Prisma } from '@prisma/client';
import { randomBytes } from 'crypto';
import { PrismaService } from '../../../shared/prisma/prisma.service';
import {
  AddParticipantInput,
  CreateTournamentInput,
  FlightActor,
  ITournamentRepository,
  RecordFlightInput,
  RecordFlightsInput,
  TournamentSummary,
  UpdateFlightInput,
  UpdateParticipantInput,
  UpdateTournamentInput,
} from '../domain/tournament.repository';
import {
  FlightBeforeReleaseError,
  FutureDayInactiveError,
  PastDayCannotAddError,
  PigeonCapExceededError,
  TournamentEndedError,
} from '../domain/tournament.errors';
import { NotFoundError, UnprocessableError } from '../../../shared/errors/common-errors';
import { addDays, zonedToUtc } from '../../../shared/date/tz';
import { loftNumbers } from '../domain/loft-numbers';
import { getTodayInTimezone, tournamentPhase } from '../domain/tournament-phase';

function dayRows(
  o: { startDate: string; numDays: number; scheduleType: string; flyTime: string },
  tz: string,
): { dayNumber: number; date: Date; releaseAt: Date }[] {
  const step = o.scheduleType === 'alternate_days' ? 2 : 1;
  return Array.from({ length: o.numDays }, (_, i) => {
    const date = addDays(o.startDate, i * step);
    return { dayNumber: i + 1, date: new Date(`${date}T00:00:00Z`), releaseAt: zonedToUtc(date, o.flyTime, tz) };
  });
}

const TX = { timeout: 20000, maxWait: 15000 };

function slugify(title: string): string {
  const base = title
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 40);
  return `${base || 'tournament'}-${randomBytes(3).toString('hex')}`;
}

@Injectable()
export class PrismaTournamentRepository implements ITournamentRepository {
  constructor(private readonly prisma: PrismaService) {}

  async create(input: CreateTournamentInput): Promise<string> {
    const organizer = await this.prisma.user.findUnique({
      where: { id: input.organizerId },
      select: { timezone: true },
    });
    const tz = organizer?.timezone ?? 'Asia/Karachi';
    const days = dayRows(input, tz);

    const t = await this.prisma.tournament.create({
      data: {
        organizerId: input.organizerId,
        title: input.title,
        rules: input.rules,
        description: input.description,
        coverUrl: input.coverUrl,
        numDays: input.numDays,
        scheduleType: input.scheduleType,
        pigeonCount: input.pigeonCount,
        flyTime: input.flyTime,
        endTime: input.endTime,
        startDate: new Date(`${input.startDate}T00:00:00Z`),
        organizerContact: input.organizerContact,
        linkSlug: slugify(input.title),
        hiddenAt: input.hidden ? new Date() : null,
        days: { create: days },
      },
      select: { id: true },
    });
    return t.id;
  }

  async update(id: string, input: UpdateTournamentInput): Promise<void> {
    const data: Record<string, unknown> = {};
    if (input.title !== undefined) data.title = input.title;
    if (input.rules !== undefined) data.rules = input.rules ?? null;
    if (input.coverUrl !== undefined) data.coverUrl = input.coverUrl;
    if (input.pigeonCount !== undefined) data.pigeonCount = input.pigeonCount;
    if (input.endTime !== undefined) data.endTime = input.endTime;
    if (input.organizerContact !== undefined) data.organizerContact = input.organizerContact ?? null;

    if (input.hide) data.hiddenAt = new Date();

    // Schedule-affecting fields + day-row regeneration — only before the
    // tournament starts (the use case sets regenerateDays accordingly).
    if (
      input.regenerateDays &&
      input.numDays !== undefined &&
      input.scheduleType !== undefined &&
      input.flyTime !== undefined &&
      input.startDate !== undefined
    ) {
      const t = await this.prisma.tournament.findUnique({
        where: { id },
        select: { organizer: { select: { timezone: true } } },
      });
      const tz = t?.organizer?.timezone ?? 'Asia/Karachi';
      const days = dayRows(
        { startDate: input.startDate, numDays: input.numDays, scheduleType: input.scheduleType, flyTime: input.flyTime },
        tz,
      );
      data.numDays = input.numDays;
      data.scheduleType = input.scheduleType;
      data.flyTime = input.flyTime;
      data.startDate = new Date(`${input.startDate}T00:00:00Z`);

      await this.prisma.$transaction([
        this.prisma.tournamentDay.deleteMany({ where: { tournamentId: id } }),
        this.prisma.tournament.update({
          where: { id },
          data: { ...data, days: { create: days } },
        }),
      ]);
      return;
    }

    await this.prisma.tournament.update({ where: { id }, data });
  }

  async softDelete(id: string): Promise<void> {
    await this.prisma.tournament.update({ where: { id }, data: { deletedAt: new Date() } });
  }

  async updateParticipant(
    tournamentId: string,
    participantId: string,
    input: UpdateParticipantInput,
  ): Promise<boolean> {
    const updated = await this.prisma.tournamentParticipant.updateMany({
      where: { id: participantId, tournamentId, deletedAt: null },
      data: input,
    });
    return updated.count > 0;
  }

  async removeParticipant(tournamentId: string, participantId: string): Promise<boolean> {
    return this.prisma.$transaction(async (tx) => {
      const removed = await tx.tournamentParticipant.updateMany({
        where: { id: participantId, tournamentId, deletedAt: null },
        data: { deletedAt: new Date(), position: null },
      });
      if (removed.count) await this.rerank(tx, tournamentId);
      return removed.count > 0;
    }, TX);
  }

  async changeFlyTime(id: string, flyTime: string): Promise<void> {
    await this.prisma.$transaction(async (tx) => {
      const t = await tx.tournament.findUniqueOrThrow({
        where: { id },
        select: { organizer: { select: { timezone: true } }, days: { select: { id: true, date: true } } },
      });
      for (const day of t.days) {
        const releaseAt = zonedToUtc(day.date.toISOString().slice(0, 10), flyTime, t.organizer.timezone);
        await tx.tournamentDay.update({ where: { id: day.id }, data: { releaseAt } });
      }
      await tx.tournament.update({ where: { id }, data: { flyTime } });
      await tx.$executeRaw`
        UPDATE pigeon_flights f
        SET duration_seconds = FLOOR(EXTRACT(EPOCH FROM (f.landing_time - d.release_at)))::int
        FROM tournament_days d WHERE d.id = f.day_id AND f.tournament_id = ${id}`;
      const early = await tx.pigeonFlight.findFirst({
        where: { tournamentId: id, durationSeconds: { lte: 0 } },
        select: { pigeonName: true },
      });
      if (early) {
        throw new UnprocessableError(`${early.pigeonName} landed before this fly time`, { fly_time: 'after a landing' });
      }
      await tx.$executeRaw`
        UPDATE participant_day_stats s SET avg_seconds = x.total
        FROM (SELECT participant_id, day_id, SUM(duration_seconds)::int AS total
              FROM pigeon_flights WHERE tournament_id = ${id} GROUP BY 1, 2) x
        WHERE s.participant_id = x.participant_id AND s.day_id = x.day_id`;
      await tx.$executeRaw`
        UPDATE tournament_participants p SET overall_avg_seconds = x.total
        FROM (SELECT participant_id, SUM(duration_seconds)::int AS total
              FROM pigeon_flights WHERE tournament_id = ${id} GROUP BY 1) x
        WHERE p.id = x.participant_id`;
      await this.rerank(tx, id);
    }, TX);
  }

  async changeNumDays(id: string, numDays: number): Promise<void> {
    await this.prisma.$transaction(async (tx) => {
      const t = await tx.tournament.findUniqueOrThrow({
        where: { id },
        select: {
          startDate: true,
          scheduleType: true,
          flyTime: true,
          organizer: { select: { timezone: true } },
          days: { select: { dayNumber: true } },
        },
      });
      const flown = await tx.pigeonFlight.findFirst({
        where: { tournamentId: id, day: { dayNumber: { gt: numDays } } },
        orderBy: { day: { dayNumber: 'desc' } },
        select: { day: { select: { dayNumber: true } } },
      });
      if (flown) {
        throw new UnprocessableError(`Day ${flown.day.dayNumber} already has landings`, { num_days: 'has landings' });
      }
      await tx.tournamentDay.deleteMany({ where: { tournamentId: id, dayNumber: { gt: numDays } } });
      const have = new Set(t.days.map((d) => d.dayNumber));
      const wanted = dayRows(
        { startDate: t.startDate.toISOString().slice(0, 10), numDays, scheduleType: t.scheduleType, flyTime: t.flyTime },
        t.organizer.timezone,
      );
      await tx.tournamentDay.createMany({
        data: wanted.filter((d) => !have.has(d.dayNumber)).map((d) => ({ ...d, tournamentId: id })),
      });
      await tx.tournament.update({ where: { id }, data: { numDays } });
    }, TX);
  }

  async findSummary(id: string): Promise<TournamentSummary | null> {
    const t = await this.prisma.tournament.findFirst({
      where: { id, deletedAt: null },
      select: {
        id: true,
        organizerId: true,
        pigeonCount: true,
        status: true,
        startDate: true,
        organizer: { select: { timezone: true } },
      },
    });
    if (!t) return null;
    const { organizer, ...summary } = t;
    return { ...summary, timezone: organizer?.timezone ?? 'Asia/Karachi' };
  }

  async findDetail(id: string, viewerId: string): Promise<any | null> {
    // The tournament and the viewer's follow/like state are independent lookups
    // (keyed by id + viewerId) — run them together to save two round-trips.
    const [t, follow, like] = await Promise.all([
      this.prisma.tournament.findFirst({
        where: { id, deletedAt: null },
        include: {
          organizer: { select: { id: true, displayName: true, username: true, photoUrl: true, timezone: true, contentHidden: true } },
          days: { orderBy: { dayNumber: 'asc' } },
        },
      }),
      this.prisma.tournamentFollow.findUnique({
        where: { tournamentId_userId: { tournamentId: id, userId: viewerId } },
        select: { id: true },
      }),
      this.prisma.tournamentLike.findUnique({
        where: { tournamentId_userId: { tournamentId: id, userId: viewerId } },
        select: { id: true },
      }),
    ]);
    if (!t || ((t.hiddenAt || t.organizer.contentHidden) && t.organizerId !== viewerId)) return null;
    const tz = t.organizer.timezone ?? 'Asia/Karachi';
    const todayStr = getTodayInTimezone(tz);
    const phase = tournamentPhase(t.status, t.days, todayStr);

    return { ...t, phase, isFollowing: !!follow, isLiked: !!like, isOrganizer: t.organizerId === viewerId };
  }

  async list(
    tab: 'all' | 'following' | 'mine' | 'upcoming' | 'ongoing' | 'past',
    userId: string,
    _cursor: string | null,
    limit: number,
  ): Promise<any[]> {
    const viewer = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { timezone: true },
    });
    const tz = viewer?.timezone ?? 'Asia/Karachi';
    const todayStr = getTodayInTimezone(tz);
    const todayStartUtc = new Date(`${todayStr}T00:00:00Z`);

    const where: any = { deletedAt: null };
    if (tab !== 'mine') Object.assign(where, { hiddenAt: null, organizer: { contentHidden: false } });
    if (tab === 'mine') {
      where.organizerId = userId;
    } else if (tab === 'following') {
      // 1. Tournaments followed directly by user
      // 2. Tournaments created by users that this viewer follows
      const [follows, userFollows] = await Promise.all([
        this.prisma.tournamentFollow.findMany({
          where: { userId },
          select: { tournamentId: true },
        }),
        this.prisma.follow.findMany({
          where: { followerId: userId },
          select: { followeeId: true },
        }),
      ]);
      const followedTourneyIds = follows.map((f) => f.tournamentId);
      const followedUserIds = userFollows.map((f) => f.followeeId);

      where.OR = [
        { id: { in: followedTourneyIds } },
        { organizerId: { in: followedUserIds } },
      ];
    } else if (tab === 'upcoming') {
      // "Coming soon" — active and not started yet (every day is in the future).
      where.status = 'active';
      where.days = {
        some: {},
        every: { date: { gt: todayStartUtc } },
      };
    } else if (tab === 'ongoing') {
      // Underway — started (a day today-or-earlier) and not finished (a day
      // today-or-later). This excludes "coming soon" races, which have no past day.
      where.status = 'active';
      where.AND = [
        { days: { some: { date: { lte: todayStartUtc } } } },
        { days: { some: { date: { gte: todayStartUtc } } } },
      ];
    } else if (tab === 'past') {
      // Completed tournaments OR tournaments where all days are in the past
      where.OR = [
        { status: 'completed' },
        {
          status: 'active',
          days: {
            none: {
              date: { gte: todayStartUtc },
            },
          },
        },
      ];
    }

    const rows = await this.prisma.tournament.findMany({
      where,
      orderBy: [{ featuredAt: { sort: 'desc', nulls: 'last' } }, { createdAt: 'desc' }],
      take: limit,
      include: {
        organizer: { select: { id: true, displayName: true, username: true, photoUrl: true } },
        days: { select: { date: true } },
      },
    });

    return rows.map((t) => ({ ...t, phase: tournamentPhase(t.status, t.days, todayStr) }));
  }

  /** A given organizer's tournaments (newest first) — for a user's profile. */
  async byOrganizer(organizerId: string, viewerId: string, limit: number): Promise<any[]> {
    const viewer = await this.prisma.user.findUnique({ where: { id: viewerId }, select: { timezone: true } });
    const todayStr = getTodayInTimezone(viewer?.timezone ?? 'Asia/Karachi');
    const rows = await this.prisma.tournament.findMany({
      where: {
        organizerId,
        deletedAt: null,
        ...(organizerId === viewerId ? {} : { hiddenAt: null, organizer: { contentHidden: false } }),
      },
      orderBy: { createdAt: 'desc' },
      take: limit,
      include: {
        organizer: { select: { id: true, displayName: true, username: true, photoUrl: true } },
        days: { select: { date: true } },
      },
    });
    return rows.map((t) => ({ ...t, phase: tournamentPhase(t.status, t.days, todayStr) }));
  }

  addParticipant(input: AddParticipantInput): Promise<any> {
    return this.prisma.tournamentParticipant.create({
      data: {
        tournamentId: input.tournamentId,
        name: input.name,
        photoUrl: input.photoUrl,
        contactNo: input.contactNo,
        phone: input.phone,
        address: input.address,
      },
    });
  }

  async recordFlight(input: RecordFlightInput): Promise<any> {
    return this.prisma.$transaction(
      async (tx) => {
        const day = await tx.tournamentDay.findUnique({
          where: { id: input.dayId },
          select: { releaseAt: true, date: true, tournamentId: true },
        });
        if (!day || day.tournamentId !== input.tournamentId) throw new NotFoundError('day');

        const tournament = await tx.tournament.findUnique({
          where: { id: input.tournamentId },
          select: { pigeonCount: true, status: true, organizer: { select: { timezone: true } } },
        });
        if (!tournament) throw new NotFoundError('tournament');
        await this.participantOf(tx, input.tournamentId, input.participantId);

        const todayStr = getTodayInTimezone(tournament.organizer.timezone);
        const dayStr = day.date.toISOString().slice(0, 10);
        if (dayStr > todayStr) throw new FutureDayInactiveError(dayStr);
        if (!input.by.admin) {
          if (dayStr < todayStr) throw new PastDayCannotAddError(dayStr);
          if (tournament.status === 'completed') throw new TournamentEndedError();
        }

        const count = await tx.pigeonFlight.count({
          where: { participantId: input.participantId, dayId: input.dayId },
        });
        if (count >= tournament.pigeonCount) throw new PigeonCapExceededError(tournament.pigeonCount);

        const durationSeconds = Math.floor(
          (input.landingTime.getTime() - day.releaseAt.getTime()) / 1000,
        );
        if (durationSeconds <= 0) throw new FlightBeforeReleaseError();

        const flight = await tx.pigeonFlight.create({
          data: {
            tournamentId: input.tournamentId,
            participantId: input.participantId,
            dayId: input.dayId,
            pigeonName: input.pigeonName,
            landingTime: input.landingTime,
            durationSeconds,
          },
        });
        if (input.by.admin) await this.logChange(tx, 'add', flight, null, input.by);

        await this.recompute(tx, input.tournamentId, input.participantId, input.dayId);
        return flight;
      },
      TX,
    );
  }

  async recordFlights(input: RecordFlightsInput): Promise<void> {
    const { tournamentId, participantId, dayId, landings } = input;
    await this.prisma.$transaction(
      async (tx) => {
        const day = await tx.tournamentDay.findUnique({
          where: { id: dayId },
          select: { releaseAt: true, tournamentId: true, tournament: { select: { pigeonCount: true } } },
        });
        if (!day || day.tournamentId !== tournamentId) throw new NotFoundError('day');

        const count = await tx.pigeonFlight.count({ where: { participantId, dayId } });
        if (count + landings.length > day.tournament.pigeonCount) {
          throw new PigeonCapExceededError(day.tournament.pigeonCount);
        }
        if (landings.some((l) => l.landingTime <= day.releaseAt)) throw new FlightBeforeReleaseError();

        await tx.pigeonFlight.createMany({
          data: landings.map((l) => ({
            tournamentId,
            participantId,
            dayId,
            pigeonName: l.pigeonName,
            landingTime: l.landingTime,
            durationSeconds: Math.floor((l.landingTime.getTime() - day.releaseAt.getTime()) / 1000),
          })),
        });
        await this.recompute(tx, tournamentId, participantId, dayId);
      },
      TX,
    );
  }

  async updateFlight(input: UpdateFlightInput): Promise<any> {
    return this.prisma.$transaction(
      async (tx) => {
        const flight = await tx.pigeonFlight.findUnique({
          where: { id: input.flightId },
          include: { day: true },
        });
        if (!flight || flight.tournamentId !== input.tournamentId || flight.participantId !== input.participantId) {
          throw new NotFoundError('flight');
        }

        const tournament = await tx.tournament.findUnique({
          where: { id: input.tournamentId },
          select: { organizerId: true },
        });
        if (!tournament) throw new NotFoundError('tournament');

        const organizer = await tx.user.findUnique({
          where: { id: tournament.organizerId },
          select: { timezone: true },
        });
        const tz = organizer?.timezone ?? 'Asia/Karachi';
        const todayStr = getTodayInTimezone(tz);
        const dayStr = flight.day.date.toISOString().slice(0, 10);

        if (dayStr > todayStr) {
          throw new FutureDayInactiveError(dayStr);
        }

        const updateData: any = {};
        if (input.pigeonName !== undefined) {
          updateData.pigeonName = input.pigeonName;
        }
        if (input.landingTime !== undefined) {
          const durationSeconds = Math.floor(
            (input.landingTime.getTime() - flight.day.releaseAt.getTime()) / 1000,
          );
          if (durationSeconds <= 0) throw new FlightBeforeReleaseError();
          updateData.landingTime = input.landingTime;
          updateData.durationSeconds = durationSeconds;
        }

        const updated = await tx.pigeonFlight.update({
          where: { id: input.flightId },
          data: updateData,
        });
        const renamed = updated.pigeonName !== flight.pigeonName;
        if (renamed || updated.landingTime.getTime() !== flight.landingTime.getTime()) {
          await this.logChange(tx, 'edit', updated, flight, input.by);
        }

        await this.recompute(tx, input.tournamentId, input.participantId, flight.dayId);
        return updated;
      },
      TX,
    );
  }

  async deleteFlight(
    tournamentId: string,
    participantId: string,
    flightId: string,
    by: FlightActor,
  ): Promise<void> {
    await this.prisma.$transaction(
      async (tx) => {
        const flight = await tx.pigeonFlight.findUnique({
          where: { id: flightId },
          include: { day: true },
        });
        if (!flight || flight.tournamentId !== tournamentId || flight.participantId !== participantId) {
          throw new NotFoundError('flight');
        }

        const tournament = await tx.tournament.findUnique({
          where: { id: tournamentId },
          select: { organizerId: true },
        });
        if (!tournament) throw new NotFoundError('tournament');

        const organizer = await tx.user.findUnique({
          where: { id: tournament.organizerId },
          select: { timezone: true },
        });
        const tz = organizer?.timezone ?? 'Asia/Karachi';
        const todayStr = getTodayInTimezone(tz);
        const dayStr = flight.day.date.toISOString().slice(0, 10);

        if (dayStr > todayStr) {
          throw new FutureDayInactiveError(dayStr);
        }

        await tx.pigeonFlight.delete({
          where: { id: flightId },
        });
        await this.logChange(tx, 'delete', flight, flight, by);

        await this.recompute(tx, tournamentId, participantId, flight.dayId);
      },
      TX,
    );
  }

  private async participantOf(tx: Prisma.TransactionClient, tournamentId: string, participantId: string) {
    const p = await tx.tournamentParticipant.findFirst({
      where: { id: participantId, tournamentId, deletedAt: null },
      select: { id: true },
    });
    if (!p) throw new NotFoundError('participant');
  }

  /** Remembers who changed a landing and what it was before. */
  private async logChange(
    tx: Prisma.TransactionClient,
    action: 'add' | 'edit' | 'delete',
    now: PigeonFlight,
    before: PigeonFlight | null,
    by: FlightActor,
  ) {
    await tx.flightChange.create({
      data: {
        tournamentId: now.tournamentId,
        participantId: now.participantId,
        dayId: now.dayId,
        flightId: now.id,
        action,
        pigeonName: now.pigeonName,
        oldName: before?.pigeonName,
        oldLanding: before?.landingTime,
        newLanding: action === 'delete' ? null : now.landingTime,
        changedBy: by.id,
        byAdmin: by.admin,
      },
    });
  }

  /** Recompute day stats + participant overall + positions + tournament overall. */
  private async recompute(tx: any, tournamentId: string, participantId: string, dayId: string) {
    // Scoring is the TOTAL flight time of all landed birds (sum of durations),
    // not the mean — the flyer with the most accumulated hours ranks highest.
    // (Column names keep the historical *Avg* spelling but now hold sums.)
    const dayAgg = await tx.pigeonFlight.aggregate({
      where: { participantId, dayId },
      _sum: { durationSeconds: true },
      _count: { _all: true },
    });
    await tx.participantDayStats.upsert({
      where: { participantId_dayId: { participantId, dayId } },
      create: {
        participantId,
        dayId,
        avgSeconds: dayAgg._sum.durationSeconds ?? null,
        returnedCount: dayAgg._count._all,
      },
      update: {
        avgSeconds: dayAgg._sum.durationSeconds ?? null,
        returnedCount: dayAgg._count._all,
      },
    });

    const overall = await tx.pigeonFlight.aggregate({
      where: { participantId },
      _sum: { durationSeconds: true },
      _count: { _all: true },
    });
    await tx.tournamentParticipant.update({
      where: { id: participantId },
      data: {
        overallAvgSeconds: overall._sum.durationSeconds ?? null,
        overallReturnedCount: overall._count._all,
      },
    });

    await this.rerank(tx, tournamentId);
  }

  /** Positions and the tournament total, from the participants still in it. */
  private async rerank(tx: any, tournamentId: string) {
    // Re-rank: higher avg = better (descending). Nulls last. Only write the rows
    // whose position actually changed — a single landing usually leaves most of
    // the order intact, so this avoids N serial UPDATEs on every flight.
    const parts = await tx.tournamentParticipant.findMany({
      where: { tournamentId, deletedAt: null },
      select: { id: true, overallAvgSeconds: true, position: true },
    });
    parts.sort(
      (a: any, b: any) => (b.overallAvgSeconds ?? -1) - (a.overallAvgSeconds ?? -1),
    );
    let pos = 1;
    for (const p of parts) {
      const newPos = pos++;
      if (p.position !== newPos) {
        await tx.tournamentParticipant.update({ where: { id: p.id }, data: { position: newPos } });
      }
    }

    const tAgg = await tx.pigeonFlight.aggregate({
      where: { tournamentId, participant: { deletedAt: null } },
      _sum: { durationSeconds: true },
    });
    await tx.tournament.update({
      where: { id: tournamentId },
      data: {
        overallAvgSeconds: tAgg._sum.durationSeconds ?? null,
      },
    });
  }

  /** Overall order, each participant with their result on every day they landed. */
  async standings(tournamentId: string): Promise<any[]> {
    const [participants, everJoined, perDay] = await Promise.all([
      this.prisma.tournamentParticipant.findMany({
        where: { tournamentId, deletedAt: null },
        orderBy: [{ overallAvgSeconds: { sort: 'desc', nulls: 'last' } }, { name: 'asc' }],
      }),
      this.everJoined(tournamentId),
      this.prisma.pigeonFlight.groupBy({
        by: ['participantId', 'dayId'],
        where: { tournamentId },
        _sum: { durationSeconds: true },
        _count: { _all: true },
      }),
    ]);
    const numbers = loftNumbers(everJoined);
    return participants.map((p) => ({
      ...p,
      loftNumber: numbers.get(p.id),
      days: perDay
        .filter((d) => d.participantId === p.id)
        .map((d) => ({
          dayId: d.dayId,
          totalSeconds: d._sum.durationSeconds ?? 0,
          returnedCount: d._count._all,
        })),
    }));
  }

  /** For the loft numbers, so the removed ones are in it too. */
  private everJoined(tournamentId: string) {
    return this.prisma.tournamentParticipant.findMany({
      where: { tournamentId },
      select: { id: true, createdAt: true },
    });
  }

  async participantDays(tournamentId: string, participantId: string): Promise<any> {
    const participant = await this.prisma.tournamentParticipant.findFirst({
      where: { id: participantId, tournamentId, deletedAt: null },
    });
    if (!participant) throw new NotFoundError('participant');
    const days = await this.prisma.tournamentDay.findMany({
      where: { tournamentId },
      orderBy: { dayNumber: 'asc' },
      include: {
        stats: { where: { participantId } },
        flights: { where: { participantId }, orderBy: { durationSeconds: 'desc' } },
      },
    });
    const loftNumber = loftNumbers(await this.everJoined(tournamentId)).get(participantId);
    return { participant: { ...participant, loftNumber }, days };
  }

  async toggleFollow(tournamentId: string, userId: string, follow: boolean): Promise<void> {
    if (follow) {
      await this.prisma.$transaction(async (tx) => {
        const created = await tx.tournamentFollow
          .create({ data: { tournamentId, userId } })
          .catch(() => null);
        if (created)
          await tx.tournament.update({
            where: { id: tournamentId },
            data: { followerCount: { increment: 1 } },
          });
      });
    } else {
      await this.prisma.$transaction(async (tx) => {
        const del = await tx.tournamentFollow.deleteMany({ where: { tournamentId, userId } });
        if (del.count)
          await tx.tournament.update({
            where: { id: tournamentId },
            data: { followerCount: { decrement: 1 } },
          });
      });
    }
  }

  async toggleLike(tournamentId: string, userId: string, like: boolean): Promise<void> {
    if (like) {
      await this.prisma.$transaction(async (tx) => {
        const created = await tx.tournamentLike
          .create({ data: { tournamentId, userId } })
          .catch(() => null);
        if (created)
          await tx.tournament.update({
            where: { id: tournamentId },
            data: { likeCount: { increment: 1 } },
          });
      });
    } else {
      await this.prisma.$transaction(async (tx) => {
        const del = await tx.tournamentLike.deleteMany({ where: { tournamentId, userId } });
        if (del.count)
          await tx.tournament.update({
            where: { id: tournamentId },
            data: { likeCount: { decrement: 1 } },
          });
      });
    }
  }

  async recordView(tournamentId: string, userId: string): Promise<void> {
    const created = await this.prisma.tournamentView
      .create({ data: { tournamentId, userId } })
      .catch(() => null);
    if (created)
      await this.prisma.tournament.update({
        where: { id: tournamentId },
        data: { viewCount: { increment: 1 } },
      });
  }
}
