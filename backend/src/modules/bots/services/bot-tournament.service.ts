import { Inject, Injectable, Logger } from '@nestjs/common';
import { AddParticipantUseCase, CreateTournamentUseCase, RecordFlightUseCase } from '../../tournaments/domain/write.use-cases';
import { ITournamentRepository, TOURNAMENT_REPOSITORY } from '../../tournaments/domain/tournament.repository';
import { getTodayInTimezone } from '../../tournaments/domain/tournament-phase';
import { PrismaService } from '../../../shared/prisma/prisma.service';
import { IContentProvider } from '../domain/content-provider.port';
import { CONTENT_PROVIDER } from '../domain/tokens';
import {
  dayEnds,
  joinTimes,
  landingTimes,
  LEAD_DAYS,
  pigeonsHome,
  registrationCloses,
  rosterNames,
} from '../domain/tournament-plan';

const MINUTE = 60_000;
const DAY = 24 * 60 * MINUTE;

/** Participants of one tournament never appear closer together than this. */
const JOIN_GAP_MS = 2 * MINUTE;
/** Loft-days written per tick, so catching up never crowds out the other bots. */
const MAX_LOFT_DAYS_PER_TICK = 20;
/** Only a landing this recent is news; older ones are filled in quietly. */
const NEWS_MS = 15 * MINUTE;

type OpenTournament = Awaited<ReturnType<BotTournamentService['openTournaments']>>[number];

/**
 * Runs the bots' tournaments the way an organizer would: announce days ahead,
 * let participants sign up bit by bit until midnight before the first day, then
 * enter every loft's landings through each flying day. See tournament-plan.ts.
 */
@Injectable()
export class BotTournamentService {
  private readonly logger = new Logger('BotTournament');

  constructor(
    private readonly createTournament: CreateTournamentUseCase,
    private readonly addParticipant: AddParticipantUseCase,
    private readonly recordFlight: RecordFlightUseCase,
    @Inject(TOURNAMENT_REPOSITORY) private readonly tournaments: ITournamentRepository,
    private readonly prisma: PrismaService,
    @Inject(CONTENT_PROVIDER) private readonly content: IContentProvider,
  ) {}

  /** Announce a tournament that starts in 3 days to 2 weeks. Nobody has joined yet. */
  async announce(botId: string): Promise<string | null> {
    const t = this.content.pickTournament();
    const startDate = await this.dateFromToday(botId, LEAD_DAYS[Math.floor(Math.random() * LEAD_DAYS.length)]);
    const r = await this.createTournament.execute({
      organizerId: botId,
      title: t.title.replace(/\d{4}$/, startDate.slice(0, 4)),
      description: `${t.pigeonCount}-pigeon race from ${t.city}. Clean sport, verified lofts.`,
      coverUrl: t.coverUrl,
      numDays: t.numDays,
      scheduleType: t.scheduleType,
      pigeonCount: t.pigeonCount,
      flyTime: t.flyTime,
      endTime: t.endTime,
      startDate,
    });
    return r.ok ? r.value.id : null;
  }

  /** Add whatever is due by `now` in the running and coming tournaments. */
  async tick(botIds: string[], now = new Date()): Promise<{ joined: number; landed: number }> {
    const done = { joined: 0, landed: 0 };
    if (botIds.length === 0) return done;

    const started: OpenTournament[] = [];
    for (const t of await this.openTournaments(botIds)) {
      if (t.days.length === 0) continue;
      const closesAt = registrationCloses(t.days[0].releaseAt, t.flyTime);
      if (now >= closesAt) started.push(t);
      else if (await this.attempt(t.id, () => this.maybeJoin(t, closesAt, now))) done.joined++;
    }
    done.landed = await this.enterLandings(started, now);
    return done;
  }

  private openTournaments(botIds: string[]) {
    return this.prisma.tournament.findMany({
      where: { organizerId: { in: botIds }, status: 'active', deletedAt: null },
      orderBy: { startDate: 'desc' },
      take: 400,
      select: {
        id: true,
        organizerId: true,
        createdAt: true,
        description: true,
        numDays: true,
        scheduleType: true,
        pigeonCount: true,
        flyTime: true,
        endTime: true,
        days: { orderBy: { dayNumber: 'asc' }, select: { id: true, releaseAt: true } },
        participants: { where: { deletedAt: null }, select: { id: true, name: true, createdAt: true } },
      },
    });
  }

  private async maybeJoin(t: OpenTournament, closesAt: Date, now: Date): Promise<boolean> {
    const due = joinTimes(t.id, t.createdAt, closesAt).filter((at) => at <= now).length;
    if (t.participants.length >= due) return false;
    const last = Math.max(0, ...t.participants.map((p) => p.createdAt.getTime()));
    if (now.getTime() - last < JOIN_GAP_MS) return false;

    const taken = new Set(t.participants.map((p) => p.name));
    const name = rosterNames(t.id, this.content.namePool(t.description ?? '')).find((n) => !taken.has(n));
    if (!name) return false;
    return (await this.addParticipant.execute(t.organizerId, { tournamentId: t.id, name })).ok;
  }

  private async enterLandings(started: OpenTournament[], now: Date): Promise<number> {
    if (started.length === 0) return 0;
    const counts = await this.prisma.pigeonFlight.groupBy({
      by: ['participantId', 'dayId'],
      where: { tournamentId: { in: started.map((t) => t.id) } },
      _count: { _all: true },
    });
    const landed = new Map(counts.map((c) => [`${c.participantId}|${c.dayId}`, c._count._all]));
    // A landing the SuperAdmin deleted stays deleted.
    const deleted = await this.prisma.flightChange.groupBy({
      by: ['participantId', 'dayId'],
      where: { tournamentId: { in: started.map((t) => t.id) }, action: 'delete', undoneAt: null },
      _count: { _all: true },
    });
    for (const d of deleted) {
      const key = `${d.participantId}|${d.dayId}`;
      landed.set(key, (landed.get(key) ?? 0) + d._count._all);
    }

    const work: { t: OpenTournament; day: { id: string; releaseAt: Date }; participantId: string; due: Date[] }[] = [];
    for (const t of started) {
      const ends = (d: { releaseAt: Date }) => dayEnds(d.releaseAt, t.flyTime, t.endTime);
      let missing = 0;
      for (const day of t.days) {
        for (const p of t.participants) {
          const due = landingTimes({
            participantId: p.id,
            dayId: day.id,
            releaseAt: day.releaseAt,
            endsAt: ends(day),
            pigeonCount: t.pigeonCount,
          })
            .filter((at) => at <= now)
            .slice(landed.get(`${p.id}|${day.id}`) ?? 0);
          if (due.length === 0) continue;
          missing++;
          work.push({ t, day, participantId: p.id, due });
        }
      }
      if (missing > 0) continue;
      if (now >= ends(t.days[t.days.length - 1])) {
        await this.attempt(t.id, () => this.prisma.tournament.update({ where: { id: t.id }, data: { status: 'completed' } }));
      } else if (t.participants.length < 2 && now.getTime() - t.days[0].releaseAt.getTime() < DAY) {
        await this.attempt(t.id, () => this.postpone(t));
      }
    }

    // Today's races first, then the most recent gaps.
    work.sort((a, b) => b.day.releaseAt.getTime() - a.day.releaseAt.getTime() || a.due[0].getTime() - b.due[0].getTime());
    let total = 0;
    for (const w of work.slice(0, MAX_LOFT_DAYS_PER_TICK)) {
      if (await this.attempt(w.t.id, () => this.enter(w, landed.get(`${w.participantId}|${w.day.id}`) ?? 0, now))) {
        total += w.due.length;
      }
    }
    return total;
  }

  private async enter(
    { t, day, participantId, due }: { t: OpenTournament; day: { id: string }; participantId: string; due: Date[] },
    already: number,
    now: Date,
  ): Promise<boolean> {
    const used = already
      ? await this.prisma.pigeonFlight.findMany({ where: { participantId, dayId: day.id }, select: { pigeonName: true } })
      : [];
    const usedNames = new Set(used.map((f) => f.pigeonName));
    const names = pigeonsHome(participantId, day.id, this.content.pigeonNames(1000), t.pigeonCount).filter(
      (n) => !usedNames.has(n),
    );
    const r = await this.recordFlight.executeMany(
      t.organizerId,
      {
        tournamentId: t.id,
        participantId,
        dayId: day.id,
        landings: due.map((landingTime, i) => ({ pigeonName: names[i] ?? `Pigeon ${already + i + 1}`, landingTime })),
      },
      // Followers hear about a loft's first pigeon of the day, not all twenty.
      { notify: already === 0 && now.getTime() - due[0].getTime() < NEWS_MS },
    );
    return r.ok;
  }

  /** Registration ended without a race (the server slept through it): fly later. */
  private async postpone(t: OpenTournament): Promise<void> {
    await this.tournaments.update(t.id, {
      regenerateDays: true,
      numDays: t.numDays,
      scheduleType: t.scheduleType,
      flyTime: t.flyTime,
      startDate: await this.dateFromToday(t.organizerId, 3),
    });
  }

  private async dateFromToday(botId: string, days: number): Promise<string> {
    const user = await this.prisma.user.findUnique({ where: { id: botId }, select: { timezone: true } });
    const today = getTodayInTimezone(user?.timezone ?? 'Asia/Karachi');
    return new Date(Date.parse(`${today}T00:00:00Z`) + days * DAY).toISOString().slice(0, 10);
  }

  /** One broken tournament must not stop the others. */
  private async attempt<T>(tournamentId: string, action: () => Promise<T>): Promise<T | null> {
    try {
      return await action();
    } catch (e) {
      this.logger.warn(`tournament ${tournamentId}: ${(e as Error).message}`);
      return null;
    }
  }
}
