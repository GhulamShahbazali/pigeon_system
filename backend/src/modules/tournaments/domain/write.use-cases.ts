import { Inject, Injectable } from '@nestjs/common';
import {
  AddParticipantInput,
  CreateTournamentInput,
  ITournamentRepository,
  RecordFlightInput,
  RecordFlightsInput,
  TOURNAMENT_REPOSITORY,
  TournamentSummary,
  UpdateFlightInput,
  UpdateParticipantInput,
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
import { getTodayInTimezone } from './tournament-phase';
import { NotificationsService } from '../../notifications/notifications.service';
import { SafetyService } from '../../safety/safety.service';

/** Whether the first day has begun: at midnight on the organizer's clock. */
function hasStarted(t: TournamentSummary): boolean {
  return !!t.startDate && getTodayInTimezone(t.timezone) >= t.startDate.toISOString().slice(0, 10);
}

@Injectable()
export class CreateTournamentUseCase {
  constructor(
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly queue: QueueService,
    private readonly safety: SafetyService,
  ) {}
  async execute(input: CreateTournamentInput): Promise<Result<{ id: string; is_hidden?: boolean }>> {
    await this.safety.slowDown(input.organizerId, 'tournament');
    const text = [input.title, input.description, input.rules].filter(Boolean).join('\n');
    const caught = await this.safety.check(text);
    const id = await this.repo.create({ ...input, hidden: !!caught });
    // Nobody else sees it, or hears of it, until the SuperAdmin has looked.
    if (caught) {
      await this.safety.flagText(caught, 'tournament', id, input.organizerId, text);
      return Ok({ id, is_hidden: true });
    }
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
  coverUrl?: string;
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
    private readonly safety: SafetyService,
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
    const started = hasStarted(t);
    const regenerateDays =
      !started &&
      cmd.numDays !== undefined &&
      cmd.scheduleType !== undefined &&
      cmd.flyTime !== undefined &&
      cmd.startDate !== undefined;

    const text = [cmd.title, cmd.rules].filter(Boolean).join('\n');
    const caught = await this.safety.check(text);

    const input: UpdateTournamentInput = {
      hide: !!caught,
      title: cmd.title,
      rules: cmd.rules,
      coverUrl: cmd.coverUrl,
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
    if (caught) await this.safety.flagText(caught, 'tournament', cmd.tournamentId, actorId, text);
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
  async execute(actorId: string, input: AddParticipantInput): Promise<Result<any>> {
    const t = await this.repo.findSummary(input.tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) return Err(new ForbiddenError('Only the organizer can add participants'));
    // Participants are locked once the tournament has started (its start date
    // reached) — no new participants may join after it's underway.
    if (hasStarted(t)) {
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

    const { loftNumber } = standings.find((p) => p.id === participant.id) ?? {};
    return Ok({ ...participant, loftNumber });
  }
}

@Injectable()
export class DeleteTournamentUseCase {
  constructor(@Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository) {}
  async execute(actorId: string, tournamentId: string): Promise<Result<null>> {
    const t = await this.repo.findSummary(tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) return Err(new ForbiddenError('Only the organizer can delete the tournament'));
    await this.repo.softDelete(tournamentId);
    return Ok(null);
  }
}

/** The organizer corrects a participant's details, or takes them off the list before the start. */
@Injectable()
export class ManageParticipantUseCase {
  constructor(
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly cache: CacheService,
    private readonly emit: EmitService,
  ) {}

  async update(
    actorId: string,
    tournamentId: string,
    participantId: string,
    input: UpdateParticipantInput,
  ): Promise<Result<null>> {
    const t = await this.repo.findSummary(tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) return Err(new ForbiddenError('Only the organizer can edit participants'));
    if (!(await this.repo.updateParticipant(tournamentId, participantId, input))) {
      return Err(new NotFoundError('participant'));
    }
    await this.publish(tournamentId);
    return Ok(null);
  }

  async remove(actorId: string, tournamentId: string, participantId: string): Promise<Result<null>> {
    const t = await this.repo.findSummary(tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) return Err(new ForbiddenError('Only the organizer can remove participants'));
    // Same lock as adding: once the race is on, its totals include this loft.
    if (hasStarted(t)) {
      return Err(
        new UnprocessableError('The tournament has started — participants can no longer be removed', {
          participant: 'tournament_started',
        }),
      );
    }
    if (!(await this.repo.removeParticipant(tournamentId, participantId))) {
      return Err(new NotFoundError('participant'));
    }
    await this.publish(tournamentId);
    return Ok(null);
  }

  private async publish(tournamentId: string): Promise<void> {
    const standings = await this.repo.standings(tournamentId);
    await this.cache.set(standingsKey(tournamentId), standings, 20);
    this.emit.toRoom(`tournament:${tournamentId}`, 'tournament.update', { tournament_id: tournamentId, standings });
  }
}

@Injectable()
export class RecordFlightUseCase {
  constructor(
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly emit: EmitService,
    private readonly cache: CacheService,
    private readonly queue: QueueService,
    private readonly safety: SafetyService,
  ) {}
  async execute(actorId: string, input: Omit<RecordFlightInput, 'by'>): Promise<Result<any>> {
    const t = await this.repo.findSummary(input.tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) return Err(new ForbiddenError('Only the organizer can record flights'));
    try {
      const flight = await this.repo.recordFlight({ ...input, by: { id: actorId, admin: false } });
      await this.safety.landingWritten(input.tournamentId, actorId, input.landingTime);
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

  /** Several landings of one participant on one day, told to followers as one. */
  async executeMany(actorId: string, input: RecordFlightsInput, opts: { notify: boolean }): Promise<Result<null>> {
    const { tournamentId, participantId, dayId, landings } = input;
    const t = await this.repo.findSummary(tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) return Err(new ForbiddenError('Only the organizer can record flights'));
    await this.repo.recordFlights(input);
    const standings = await this.repo.standings(tournamentId);
    await this.cache.set(standingsKey(tournamentId), standings, 20);
    this.emit.toRoom(`tournament:${tournamentId}`, 'tournament.update', {
      tournament_id: tournamentId,
      day_id: dayId,
      standings,
    });
    if (opts.notify) {
      await this.queue.add(QUEUES.tournamentFanout, 'fanout', {
        tournamentId,
        organizerId: actorId,
        type: 'tournament_day_results',
        entityId: tournamentId,
        participantId,
        pigeonName: landings[0].pigeonName,
        landingTime: landings[0].landingTime.toISOString(),
      });
    }
    return Ok(null);
  }
}

@Injectable()
export class UpdateFlightUseCase {
  constructor(
    @Inject(TOURNAMENT_REPOSITORY) private readonly repo: ITournamentRepository,
    private readonly emit: EmitService,
    private readonly cache: CacheService,
    private readonly safety: SafetyService,
  ) {}
  async execute(actorId: string, input: Omit<UpdateFlightInput, 'by'>): Promise<Result<any>> {
    const t = await this.repo.findSummary(input.tournamentId);
    if (!t) return Err(new NotFoundError('tournament'));
    if (t.organizerId !== actorId) return Err(new ForbiddenError('Only the organizer can edit flights'));
    try {
      const flight = await this.repo.updateFlight({ ...input, by: { id: actorId, admin: false } });
      await this.safety.landingChanged(input.tournamentId, actorId, input.flightId);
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
      await this.repo.deleteFlight(tournamentId, participantId, flightId, { id: actorId, admin: false });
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
