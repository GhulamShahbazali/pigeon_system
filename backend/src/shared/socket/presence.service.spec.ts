import { PresenceService } from './presence.service';

/** Just enough of a Redis sorted set for PresenceService. */
class FakeRedis {
  z = new Map<string, number>();
  zscore = async (_: string, m: string) => (this.z.has(m) ? String(this.z.get(m)) : null);
  zadd = async (_: string, ...a: (string | number)[]) => {
    for (let i = 0; i < a.length; i += 2) this.z.set(String(a[i + 1]), Number(a[i]));
  };
  zrem = async (_: string, m: string) => (this.z.delete(m) ? 1 : 0);
  zmscore = async (_: string, ...ms: string[]) =>
    ms.map((m) => (this.z.has(m) ? String(this.z.get(m)) : null));
  zremrangebyscore = async (_: string, __: string, max: number) => {
    for (const [m, s] of this.z) if (s <= max) this.z.delete(m);
  };
}

describe('PresenceService', () => {
  let redis: FakeRedis;
  let hidden: string[];
  let sent: { to: string; payload: any }[];
  let svc: PresenceService;

  beforeEach(() => {
    jest.useFakeTimers().setSystemTime(1_000_000_000);
    redis = new FakeRedis();
    hidden = [];
    sent = [];
    const prisma = {
      userPrivacyPreferences: {
        findUnique: async ({ where }: any) => ({ showOnlineStatus: !hidden.includes(where.userId) }),
        findMany: async ({ where }: any) =>
          hidden.filter((id) => where.userId.in.includes(id)).map((userId) => ({ userId })),
      },
      conversationParticipant: { findMany: async () => [{ userId: 'partner' }] },
    };
    const emit = { toUser: (to: string, _: string, payload: any) => sent.push({ to, payload }) };
    svc = new PresenceService({ client: redis } as any, prisma as any, emit as any);
  });
  afterEach(() => jest.useRealTimers());

  it('tells chat partners once on coming online and once on leaving', async () => {
    await svc.enter('a');
    await svc.enter('a'); // second device
    await svc.leave('a');
    await svc.leave('a');
    expect(sent).toEqual([
      { to: 'partner', payload: { user_id: 'a', online: true } },
      { to: 'partner', payload: { user_id: 'a', online: false } },
    ]);
  });

  it('expires a user whose process died without a disconnect', async () => {
    await svc.enter('a');
    expect(await svc.visibleOnline(['a', 'b'])).toEqual(new Set(['a']));
    jest.advanceTimersByTime(80_000);
    expect(await svc.visibleOnline(['a'])).toEqual(new Set());
  });

  it('keeps a user online while heartbeats continue', async () => {
    await svc.enter('a');
    for (let i = 0; i < 5; i++) {
      jest.advanceTimersByTime(25_000);
      await svc.heartbeat(['a']);
    }
    expect(await svc.visibleOnline(['a'])).toEqual(new Set(['a']));
  });

  it('never reveals a user who turned online status off', async () => {
    hidden = ['a'];
    await svc.enter('a');
    expect(sent).toEqual([]);
    expect(await svc.visibleOnline(['a'])).toEqual(new Set());
  });

  it('reads as offline instead of throwing when Redis is down', async () => {
    redis.zmscore = async () => {
      throw new Error('down');
    };
    expect(await svc.visibleOnline(['a'])).toEqual(new Set());
  });
});
