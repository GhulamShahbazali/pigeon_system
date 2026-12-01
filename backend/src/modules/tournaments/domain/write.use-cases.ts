import { Inject, Injectable } from '@nestjs/common';
import {
  AddParticipantInput,
  CreateTournamentInput,
  ITournamentRepository,
  RecordFlightInput,
  TOURNAMENT_REPOSITORY,
  UpdateFlightInput,
  UpdateTournamentInput,
} from './tournament.repository';
import { Err, Ok, Result } from '../../../shared/result/result';
import { DomainError } from '../../../shared/errors/domain-error';
import { ForbiddenError, NotFoundError, UnprocessableError } from '../../../shared/errors/common-errors';
import { EmitService } from '../../../shared/socket/emit.service';
import { QueueService } from '../../../shared/queue/queue.service';
import { QUEUES } from '../../../shared/queue/queue.constants';
import { CacheService } from '../../../shared/cache/cache.service';
import { standingsKey } from './read.use-cases';
import { NotificationsService } from '../../notifications/notifications.service';

/** Calendar-day comparison helper (UTC midnight), ignoring time-of-day. */
function _startOfUtcDay(d: Date): number {
  return Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate());
}

@Injectable()
export class CreateTournamentUseCase {
  constructor(
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly queue: QueueService,
  ) {}
  async execute(input: CreateTournamentInput): Promise<Result<{ id: string }>> {
    const id = await this.repo.create(input);
    // Notify the organizer's social followers that a new tournament is up.
    await this.queue.add(QUEUES.followerFanout, 'fanout', {
      actorId: input.organizerId,
      type: 'tournament_created',
      entityType: 'tournament',
      entityId: id,
    });
    return Ok({ id });
  }
}

export interface UpdateTournamentCommand {
  tournamentId: string;
  title?: string;
  rules?: string;
  pigeonCount?: number;
  numDays?: number;
  scheduleType?: 'every_day' | 'alternate_days';
  flyTime?: string;
  endTime?: string;
  startDate?: string;
  organizerContact?: string;
}

@Injectable()
export class UpdateTournamentUseCase {
  constructor(
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly emit: EmitService,
  ) {}
  async execute(actorId: string, cmd: UpdateTournamentCommand): Promise<Result<null>> {
    const t = await this.repo.findSummary(cmd.tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) {
      return Err(new ForbiddenError('Only the organizer can edit the tournament'));
    }

    // Day rows are derived from start_date/num_days/schedule_type/fly_time. They
    // can only be regenerated before the tournament starts — once underway,
    // regenerating would clobber recorded flights, so those fields are ignored.
    const started = !!t.startDate && _startOfUtcDay(new Date()) >= _startOfUtcDay(t.startDate);
    const regenerateDays =
      !started &&
      cmd.numDays !== undefined &&
      cmd.scheduleType !== undefined &&
      cmd.flyTime !== undefined &&
      cmd.startDate !== undefined;

    const input: UpdateTournamentInput = {
      title: cmd.title,
      rules: cmd.rules,
      pigeonCount: cmd.pigeonCount,
      endTime: cmd.endTime,
      organizerContact: cmd.organizerContact,
      regenerateDays,
      numDays: regenerateDays ? cmd.numDays : undefined,
      scheduleType: regenerateDays ? cmd.scheduleType : undefined,
      flyTime: regenerateDays ? cmd.flyTime : undefined,
      startDate: regenerateDays ? cmd.startDate : undefined,
    };
    await this.repo.update(cmd.tournamentId, input);
    this.emit.toRoom(`tournament:${cmd.tournamentId}`, 'tournament.update', {
      tournament_id: cmd.tournamentId,
    });
    return Ok(null);
  }
}

@Injectable()
export class AddParticipantUseCase {
  constructor(
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly cache: CacheService,
    private readonly queue: QueueService,
    private readonly emit: EmitService,
  ) {}
  async execute(
    actorId: string,
    input: AddParticipantInput,
    opts?: { allowAfterStart?: boolean },
  ): Promise<Result<any>> {
    const t = await this.repo.findSummary(input.tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) return Err(new ForbiddenError('Only the organizer can add participants'));
    // Participants are locked once the tournament has started (its start date
    // reached) — no new participants may join after it's underway. (The bot
    // seeder passes allowAfterStart to backfill historical/running tournaments.)
    if (!opts?.allowAfterStart && t.startDate && _startOfUtcDay(new Date()) >= _startOfUtcDay(t.startDate)) {
      return Err(
        new UnprocessableError('The tournament has started — new participants can no longer be added', {
          participant: 'tournament_started',
        }),
      );
    }
    const participant = await this.repo.addParticipant(input);
    // Recompute standings so viewers in the room see the new participant live,
    // and refresh the cache (instead of just dropping it).
    const standings = await this.repo.standings(input.tournamentId);
    await this.cache.set(standingsKey(input.tournamentId), standings, 20);
    this.emit.toRoom(`tournament:${input.tournamentId}`, 'tournament.update', {
      tournament_id: input.tournamentId,
      standings,
    });

    // Notify the organizer's followers AND everyone following this tournament.
    await this.queue.add(QUEUES.tournamentFanout, 'fanout', {
      tournamentId: input.tournamentId,
      organizerId: actorId,
      type: 'participant_added',
      entityId: input.tournamentId,
      participantId: (participant as any)?.id,
      participantName: input.name,
    });

    return Ok(participant);
  }
}

@Injectable()
export class RecordFlightUseCase {
  constructor(
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly emit: EmitService,
    private readonly cache: CacheService,
    private readonly queue: QueueService,
  ) {}
  async execute(actorId: string, input: RecordFlightInput): Promise<Result<any>> {
    const t = await this.repo.findSummary(input.tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) return Err(new ForbiddenError('Only the organizer can record flights'));
    try {
      const flight = await this.repo.recordFlight(input);
      // Fresh standings recomputed in the write txn → refresh cache + push to watchers.
      const standings = await this.repo.standings(input.tournamentId);
      await this.cache.set(standingsKey(input.tournamentId), standings, 20);
      this.emit.toRoom(`tournament:${input.tournamentId}`, 'tournament.update', {
        tournament_id: input.tournamentId,
        day_id: input.dayId,
        standings,
      });

      // Notify the organizer's followers AND everyone following this tournament,
      // carrying the specifics (which loft's pigeon landed, and when).
      await this.queue.add(QUEUES.tournamentFanout, 'fanout', {
        tournamentId: input.tournamentId,
        organizerId: actorId,
        type: 'tournament_day_results',
        entityId: input.tournamentId,
        participantId: input.participantId,
        pigeonName: input.pigeonName,
        landingTime: input.landingTime.toISOString(),
      });

      return Ok(flight);
    } catch (e) {
      if (e instanceof DomainError) return Err(e);
      throw e;
    }
  }
}

@Injectable()
export class UpdateFlightUseCase {
  constructor(
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly emit: EmitService,
    private readonly cache: CacheService,
  ) {}
  async execute(actorId: string, input: UpdateFlightInput): Promise<Result<any>> {
    const t = await this.repo.findSummary(input.tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) return Err(new ForbiddenError('Only the organizer can edit flights'));
    try {
      const flight = await this.repo.updateFlight(input);
      const standings = await this.repo.standings(input.tournamentId);
      await this.cache.set(standingsKey(input.tournamentId), standings, 20);
      this.emit.toRoom(`tournament:${input.tournamentId}`, 'tournament.update', {
        tournament_id: input.tournamentId,
        standings,
      });
      return Ok(flight);
    } catch (e) {
      if (e instanceof DomainError) return Err(e);
      throw e;
    }
  }
}

@Injectable()
export class DeleteFlightUseCase {
  constructor(
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly emit: EmitService,
    private readonly cache: CacheService,
  ) {}
  async execute(actorId: string, tournamentId: string, participantId: string, flightId: string): Promise<Result<null>> {
    const t = await this.repo.findSummary(tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) return Err(new ForbiddenError('Only the organizer can delete flights'));
    try {
      await this.repo.deleteFlight(tournamentId, participantId, flightId);
      const standings = await this.repo.standings(tournamentId);
      await this.cache.set(standingsKey(tournamentId), standings, 20);
      this.emit.toRoom(`tournament:${tournamentId}`, 'tournament.update', {
        tournament_id: tournamentId,
        standings,
      });
      return Ok(null);
    } catch (e) {
      if (e instanceof DomainError) return Err(e);
      throw e;
    }
  }
}

@Injectable()
export class TournamentSocialUseCase {
  constructor(
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly notifications: NotificationsService,
  ) {}

  async follow(tid: string, uid: string): Promise<void> {
    await this.repo.toggleFollow(tid, uid, true);
    const summary = await this.repo.findSummary(tid);
    if (summary && summary.organizerId !== uid) {
      await this.notifications.notify({
        recipientId: summary.organizerId,
        type: 'tournament_follow',
        entityType: 'tournament',
        entityId: tid,
        actorId: uid,
      });
    }
  }

  unfollow = (tid: string, uid: string) => this.repo.toggleFollow(tid, uid, false);

  async like(tid: string, uid: string): Promise<void> {
    await this.repo.toggleLike(tid, uid, true);
    const summary = await this.repo.findSummary(tid);
    if (summary && summary.organizerId !== uid) {
      await this.notifications.notify({
        recipientId: summary.organizerId,
        type: 'content_like',
        entityType: 'tournament',
        entityId: tid,
        actorId: uid,
      });
    }
  }

  unlike = (tid: string, uid: string) => this.repo.toggleLike(tid, uid, false);
}
