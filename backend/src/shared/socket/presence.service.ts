import { Injectable, Logger } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { RedisService } from '../redis/redis.service';
import { EmitService } from './emit.service';

/** Sorted set: member = user id, score = last heartbeat (epoch ms). */
const KEY = 'presence:active';
/** Without a heartbeat for this long a user counts as offline. */
const TTL_MS = 75_000;
/** How often the gateway refreshes its connected users (must be well under TTL). */
export const PRESENCE_HEARTBEAT_MS = 25_000;

/**
 * Who is online. Heartbeat-based rather than a connect/disconnect counter, so a
 * crashed or redeployed process can never leave someone stuck "online".
 * Honours the user's `showOnlineStatus` privacy preference, and only tells the
 * people they actually chat with. Best-effort: Redis/DB errors read as offline.
 */
@Injectable()
export class PresenceService {
  private readonly logger = new Logger('Presence');

  constructor(
    private readonly redis: RedisService,
    private readonly prisma: PrismaService,
    private readonly emit: EmitService,
  ) {}

  async enter(userId: string): Promise<void> {
    try {
      const last = await this.redis.client.zscore(KEY, userId);
      await this.redis.client.zadd(KEY, Date.now(), userId);
      const wasOnline = last !== null && Number(last) > Date.now() - TTL_MS;
      if (!wasOnline) await this.notifyPartners(userId, true);
    } catch (e) {
      this.logger.warn(`enter failed: ${(e as Error).message}`);
    }
  }

  async leave(userId: string): Promise<void> {
    try {
      const removed = await this.redis.client.zrem(KEY, userId);
      if (removed) await this.notifyPartners(userId, false);
    } catch (e) {
      this.logger.warn(`leave failed: ${(e as Error).message}`);
    }
  }

  async heartbeat(userIds: string[]): Promise<void> {
    try {
      const now = Date.now();
      if (userIds.length) {
        await this.redis.client.zadd(KEY, ...userIds.flatMap((id) => [now, id]));
      }
      await this.redis.client.zremrangebyscore(KEY, '-inf', now - TTL_MS);
    } catch (e) {
      this.logger.warn(`heartbeat failed: ${(e as Error).message}`);
    }
  }

  /** The subset of [userIds] who are online AND allow others to see it. */
  async visibleOnline(userIds: string[]): Promise<Set<string>> {
    if (!userIds.length) return new Set();
    try {
      const scores = await this.redis.client.zmscore(KEY, ...userIds);
      const cutoff = Date.now() - TTL_MS;
      const online = userIds.filter((_, i) => scores[i] !== null && Number(scores[i]) > cutoff);
      if (!online.length) return new Set();
      const hidden = await this.prisma.userPrivacyPreferences.findMany({
        where: { userId: { in: online }, showOnlineStatus: false },
        select: { userId: true },
      });
      const hiddenIds = new Set(hidden.map((h) => h.userId));
      return new Set(online.filter((id) => !hiddenIds.has(id)));
    } catch (e) {
      this.logger.warn(`lookup failed: ${(e as Error).message}`);
      return new Set();
    }
  }

  private async notifyPartners(userId: string, online: boolean): Promise<void> {
    const [prefs, partners] = await Promise.all([
      this.prisma.userPrivacyPreferences.findUnique({
        where: { userId },
        select: { showOnlineStatus: true },
      }),
      this.prisma.conversationParticipant.findMany({
        where: {
          userId: { not: userId },
          conversation: {
            status: 'accepted',
            deletedAt: null,
            participants: { some: { userId } },
          },
        },
        select: { userId: true },
      }),
    ]);
    if (prefs && !prefs.showOnlineStatus) return;
    for (const p of partners) {
      this.emit.toUser(p.userId, 'presence.update', { user_id: userId, online });
    }
  }
}
