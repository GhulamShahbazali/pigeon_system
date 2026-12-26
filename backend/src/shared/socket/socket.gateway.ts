import { Logger, OnModuleDestroy } from '@nestjs/common';
import {
  OnGatewayConnection,
  OnGatewayDisconnect,
  OnGatewayInit,
  SubscribeMessage,
  WebSocketGateway,
  WebSocketServer,
  ConnectedSocket,
  MessageBody,
} from '@nestjs/websockets';
import { createAdapter } from '@socket.io/redis-adapter';
import { Server, Socket } from 'socket.io';
import { JwtService } from '../auth/jwt.service';
import { RedisService } from '../redis/redis.service';
import { EmitService } from './emit.service';
import { PRESENCE_HEARTBEAT_MS, PresenceService } from './presence.service';

@WebSocketGateway({ cors: { origin: '*' } })
export class SocketGateway
  implements OnGatewayInit, OnGatewayConnection, OnGatewayDisconnect, OnModuleDestroy
{
  private readonly logger = new Logger('Socket');
  @WebSocketServer() server!: Server;
  private heartbeat?: NodeJS.Timeout;

  constructor(
    private readonly jwt: JwtService,
    private readonly redis: RedisService,
    private readonly emit: EmitService,
    private readonly presence: PresenceService,
  ) {}

  afterInit(server: Server): void {
    const pub = this.redis.duplicate();
    const sub = this.redis.duplicate();
    server.adapter(createAdapter(pub, sub));
    this.emit.setServer(server);
    this.heartbeat = setInterval(() => {
      const ids = new Set<string>();
      for (const s of server.sockets.sockets.values()) {
        if (s.data.userId && s.data.active) ids.add(s.data.userId);
      }
      void this.presence.heartbeat([...ids]);
    }, PRESENCE_HEARTBEAT_MS);
    this.logger.log('Socket.io gateway ready (Redis adapter wired)');
  }

  onModuleDestroy(): void {
    clearInterval(this.heartbeat);
  }

  handleConnection(client: Socket): void {
    try {
      const token = (client.handshake.auth?.token || client.handshake.query?.token) as string;
      const claims = this.jwt.verify(token);
      client.data.userId = claims.sub;
      client.data.active = true;
      client.join(`user:${claims.sub}`);
    } catch {
      client.disconnect(true);
      return;
    }
    void this.presence.enter(client.data.userId);
  }

  async handleDisconnect(client: Socket): Promise<void> {
    if (client.data.userId) await this.leaveIfLast(client.data.userId);
  }

  /** The app went to the background / came back — online means "in the app". */
  @SubscribeMessage('presence.set')
  async presenceSet(@ConnectedSocket() c: Socket, @MessageBody() b: { active: boolean }) {
    const userId = c.data.userId as string | undefined;
    if (!userId) return this.ack();
    c.data.active = b?.active === true;
    if (c.data.active) await this.presence.enter(userId);
    else await this.leaveIfLast(userId);
    return this.ack();
  }

  /** Offline only once no other device of theirs (on any instance) is active. */
  private async leaveIfLast(userId: string): Promise<void> {
    try {
      const others = await this.server.in(`user:${userId}`).fetchSockets();
      if (others.some((s) => s.data.active)) return;
    } catch {
      return; // can't tell → let the heartbeat TTL expire them
    }
    await this.presence.leave(userId);
  }

  private ack(): { ok: true } {
    return { ok: true };
  }

  @SubscribeMessage('tournament.subscribe')
  tSub(@ConnectedSocket() c: Socket, @MessageBody() b: { tournament_id: string }) {
    c.join([`tournament:${b.tournament_id}`, `tournament:${b.tournament_id}:counts`]);
    return this.ack();
  }
  @SubscribeMessage('tournament.unsubscribe')
  tUnsub(@ConnectedSocket() c: Socket, @MessageBody() b: { tournament_id: string }) {
    c.leave(`tournament:${b.tournament_id}`);
    c.leave(`tournament:${b.tournament_id}:counts`);
    return this.ack();
  }

  @SubscribeMessage('record.subscribe')
  rSub(@ConnectedSocket() c: Socket, @MessageBody() b: { record_id: string }) {
    c.join([`record:${b.record_id}`, `record:${b.record_id}:counts`]);
    return this.ack();
  }
  @SubscribeMessage('record.unsubscribe')
  rUnsub(@ConnectedSocket() c: Socket, @MessageBody() b: { record_id: string }) {
    c.leave(`record:${b.record_id}`);
    c.leave(`record:${b.record_id}:counts`);
    return this.ack();
  }

  @SubscribeMessage('post.counts.subscribe')
  pSub(@ConnectedSocket() c: Socket, @MessageBody() b: { post_id: string }) {
    c.join(`post:${b.post_id}:counts`);
    return this.ack();
  }
  @SubscribeMessage('post.counts.unsubscribe')
  pUnsub(@ConnectedSocket() c: Socket, @MessageBody() b: { post_id: string }) {
    c.leave(`post:${b.post_id}:counts`);
    return this.ack();
  }

  @SubscribeMessage('feed.subscribe')
  fSub(@ConnectedSocket() c: Socket) {
    c.join('feed:global');
    return this.ack();
  }
  @SubscribeMessage('feed.unsubscribe')
  fUnsub(@ConnectedSocket() c: Socket) {
    c.leave('feed:global');
    return this.ack();
  }

  @SubscribeMessage('chat.subscribe')
  cSub(@ConnectedSocket() c: Socket, @MessageBody() b: { conversation_id: string }) {
    c.join(`chat:${b.conversation_id}`);
    return this.ack();
  }
  @SubscribeMessage('chat.unsubscribe')
  cUnsub(@ConnectedSocket() c: Socket, @MessageBody() b: { conversation_id: string }) {
    c.leave(`chat:${b.conversation_id}`);
    return this.ack();
  }
}
