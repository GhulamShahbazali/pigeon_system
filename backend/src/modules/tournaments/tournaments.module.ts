import { Module } from '@nestjs/common';
import { AdminTournamentsController } from './admin/admin-tournaments.controller';
import { AdminTournamentsService } from './admin/admin-tournaments.service';
import { TournamentsController } from './presentation/tournaments.controller';
import {
  CreateTournamentUseCase,
  UpdateTournamentUseCase,
  DeleteTournamentUseCase,
  AddParticipantUseCase,
  ManageParticipantUseCase,
  RecordFlightUseCase,
  UpdateFlightUseCase,
  DeleteFlightUseCase,
  TournamentSocialUseCase,
} from './domain/write.use-cases';
import { TournamentQueries } from './domain/read.use-cases';
import { PrismaTournamentRepository } from './data/prisma-tournament.repository';
import { TOURNAMENT_REPOSITORY } from './domain/tournament.repository';

@Module({
  controllers: [TournamentsController, AdminTournamentsController],
  providers: [
    CreateTournamentUseCase,
    UpdateTournamentUseCase,
    DeleteTournamentUseCase,
    AddParticipantUseCase,
    ManageParticipantUseCase,
    RecordFlightUseCase,
    UpdateFlightUseCase,
    DeleteFlightUseCase,
    TournamentSocialUseCase,
    TournamentQueries,
    AdminTournamentsService,
    { provide: TOURNAMENT_REPOSITORY, useClass: PrismaTournamentRepository },
  ],
  exports: [
    AdminTournamentsService,
    TOURNAMENT_REPOSITORY,
    CreateTournamentUseCase,
    AddParticipantUseCase,
    RecordFlightUseCase,
    UpdateFlightUseCase,
    DeleteFlightUseCase,
  ],
})
export class TournamentsModule {}
