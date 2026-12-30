import { Global, Module } from '@nestjs/common';
import { JwtService } from './jwt.service';
import { AuthGuard } from './auth.guard';
import { SessionsService } from './sessions.service';

@Global()
@Module({
  providers: [JwtService, AuthGuard, SessionsService],
  exports: [JwtService, AuthGuard, SessionsService],
})
export class SharedAuthModule {}
