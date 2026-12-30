import { Module } from '@nestjs/common';
import { BotsModule } from '../bots/bots.module';
import { ModerationModule } from '../moderation/moderation.module';
import { RecordsModule } from '../records/records.module';
import { ActivityLogService } from './activity-log.service';
import { AdminController } from './admin.controller';
import { BroadcastSender } from './broadcast-sender';
import { BroadcastsService } from './broadcasts.service';
import { OverviewService } from './overview.service';
import { RecordsAdminService } from './records-admin.service';

/** The parts of the panel that look over the whole app. */
@Module({
  imports: [BotsModule, ModerationModule, RecordsModule],
  controllers: [AdminController],
  providers: [OverviewService, RecordsAdminService, ActivityLogService, BroadcastsService, BroadcastSender],
})
export class AdminModule {}
