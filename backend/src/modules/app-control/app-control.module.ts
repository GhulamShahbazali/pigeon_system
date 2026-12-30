import { Global, Module } from '@nestjs/common';
import { AppConfigService } from './app-config.service';
import { AppControlController } from './app-control.controller';
import { AppStatusService } from './app-status.service';

@Global()
@Module({
  controllers: [AppControlController],
  providers: [AppConfigService, AppStatusService],
  exports: [AppConfigService],
})
export class AppControlModule {}
