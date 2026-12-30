import { Module } from '@nestjs/common';
import { AdminPeopleController } from './admin-people.controller';
import { TournamentsModule } from '../tournaments/tournaments.module';
import { AdminPostsService } from './admin-posts.service';
import { AdminUsersService } from './admin-users.service';
import { ModerationController } from './moderation.controller';
import { SafetyAdminController } from './safety-admin.controller';
import { SafetyAdminService } from './safety-admin.service';
import { SuspensionSweeper } from './suspension-sweeper';

@Module({
  imports: [TournamentsModule],
  controllers: [ModerationController, AdminPeopleController, SafetyAdminController],
  providers: [SafetyAdminService, AdminUsersService, AdminPostsService, SuspensionSweeper],
  exports: [SafetyAdminService],
})
export class ModerationModule {}
