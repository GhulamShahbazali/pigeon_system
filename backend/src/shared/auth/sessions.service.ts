import { Injectable } from '@nestjs/common';
import { RedisService } from '../redis/redis.service';
import { SuspensionState } from './suspension';

const CACHE_SEC = 3600;
const TOKEN_LIFE_SEC = 7 * 24 * 3600;

/** What the guard remembers about signed-in people, and how to make it forget. */
@Injectable()
export class SessionsService {
  constructor(private readonly redis: RedisService) {}

  async cache(jti: string, user: { id: string; role: string } & SuspensionState): Promise<void> {
    const c = this.redis.client;
    await c.hset(`session:${jti}`, {
      id: user.id,
      role: user.role,
      is_suspended: user.isSuspended ? '1' : '0',
      suspended_until: user.suspendedUntil?.toISOString() ?? '',
    });
    await c.expire(`session:${jti}`, CACHE_SEC);
    await c.sadd(`user_sessions:${user.id}`, jti);
  }

  /** The next request of each of their sessions reads the account from the database again. */
  async refresh(userId: string): Promise<void> {
    const c = this.redis.client;
    const jtis = await c.smembers(`user_sessions:${userId}`);
    if (jtis.length) await c.del(...jtis.map((j) => `session:${j}`));
  }

  /** Every token issued until now stops working. */
  async revokeAll(userId: string): Promise<void> {
    const now = Math.floor(Date.now() / 1000);
    await this.redis.client.set(`revoked_before:${userId}`, String(now), 'EX', TOKEN_LIFE_SEC);
    await this.refresh(userId);
  }

  async isRevoked(userId: string, issuedAt: number | undefined): Promise<boolean> {
    const before = await this.redis.client.get(`revoked_before:${userId}`);
    return before !== null && (issuedAt ?? 0) < Number(before);
  }
}
