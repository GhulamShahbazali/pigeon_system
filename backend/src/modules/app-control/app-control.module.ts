import { Global, Module } from '@nestjs/common';
import { AdsModule } from '../ads/ads.module';
import { AppConfigService } from './app-config.service';
import { AppControlController } from './app-control.controller';
import { AppStatusService } from './app-status.service';

@Global()
@Module({
  imports: [AdsModule],
  controllers: [AppControlController],
  providers: [AppConfigService, AppStatusService],
  exports: [AppConfigService],
})
export class AppControlModule {}
