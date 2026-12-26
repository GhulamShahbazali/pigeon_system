import { Global, Module } from '@nestjs/common';
import { EmitService } from './emit.service';
import { PresenceService } from './presence.service';
import { SocketGateway } from './socket.gateway';

@Global()
@Module({
  providers: [EmitService, PresenceService, SocketGateway],
  exports: [EmitService, PresenceService],
})
export class SocketModule {}
