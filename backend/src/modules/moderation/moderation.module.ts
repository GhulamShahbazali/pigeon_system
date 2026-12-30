import { Module } from '@nestjs/common';
import { AdminPeopleController } from './admin-people.controller';
import { AdminPostsService } from './admin-posts.service';
import { AdminUsersService } from './admin-users.service';
import { ModerationController } from './moderation.controller';
import { ModerationService } from './moderation.service';
import { SuspensionSweeper } from './suspension-sweeper';

@Module({
  controllers: [ModerationController, AdminPeopleController],
  providers: [ModerationService, AdminUsersService, AdminPostsService, SuspensionSweeper],
})
export class ModerationModule {}
