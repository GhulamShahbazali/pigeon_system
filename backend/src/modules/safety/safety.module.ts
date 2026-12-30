import { Global, Module } from '@nestjs/common';
import { SafetyConfigService } from './safety-config.service';
import { SafetyService } from './safety.service';

@Global()
@Module({ providers: [SafetyConfigService, SafetyService], exports: [SafetyConfigService, SafetyService] })
export class SafetyModule {}
