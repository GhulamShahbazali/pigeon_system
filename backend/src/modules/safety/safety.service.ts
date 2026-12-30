import { Injectable, Logger } from '@nestjs/common';
import { Prisma, ReportTargetType, SafetyKind } from '@prisma/client';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { RedisService } from '../../shared/redis/redis.service';
import { RateLimitError, TextNotAllowedError } from '../../shared/errors/common-errors';
import { LATE_MS, minutesLate } from '../tournaments/admin/result-checks';
import { SafetyConfigService } from './safety-config.service';
import { Caught, checkText } from './word-check';

/** More than this many people on one phone is worth a look. */
export const PEOPLE_PER_PHONE = 3;

/** How many of each one person may make in a while. */
export const LIMITS = {
  post: { most: 10, seconds: 600 },
  tournament: { most: 5, seconds: 3600 },
  message: { most: 40, seconds: 60 },
};

interface Flag {
  kind: SafetyKind;
  targetType: ReportTargetType;
  targetId: string;
  userId: string;
  text?: string | null;
  data?: Prisma.InputJsonObject;
}

/**
 * Catches what is not allowed by itself and leaves it in the panel under Safety.
 * What each check does is set there. Bots are never flagged.
 */
@Injectable()
export class SafetyService {
  private readonly logger = new Logger('Safety');

  constructor(
    private readonly prisma: PrismaService,
    private readonly redis: RedisService,
    private readonly config: SafetyConfigService,
  ) {}

  async check(text: string | undefined | null, isPrivate = false): Promise<Caught | null> {
    if (!text) return null;
    const c = await this.config.get();
    return checkText(
      text,
      { betting: c.catchBetting, abuse: c.catchAbuse, illegal: c.catchIllegal, words: c.words },
      isPrivate,
    );
  }

  flagText(caught: Caught, targetType: 'post' | 'tournament', targetId: string, userId: string, text?: string) {
    return this.flag({ kind: caught.kind, targetType, targetId, userId, text, data: { match: caught.match } });
  }

  /**
   * For text that cannot wait for the SuperAdmin: a message or a name. Private
   * text is never kept, only how often it happened.
   */
  async refuse(userId: string, text: string | undefined | null, isPrivate = false): Promise<void> {
    const caught = await this.check(text, isPrivate);
    if (!caught) return;
    await this.flag({
      kind: caught.kind,
      targetType: 'user',
      targetId: userId,
      userId,
      text: isPrivate ? null : text,
      data: { where: isPrivate ? 'message' : 'profile' },
    });
    throw new TextNotAllowedError();
  }

  async slowDown(userId: string, what: keyof typeof LIMITS): Promise<void> {
    if (!(await this.config.get()).catchFlood) return;
    const { most, seconds } = LIMITS[what];
    const key = `safety:${what}:${userId}`;
    const n = await this.redis.client.incr(key);
    if (n === 1) await this.redis.client.expire(key, seconds);
    if (n <= most || (await this.isBot(userId))) return;
    // Once per burst, not once per refused try.
    if (n === most + 1) await this.flag({ kind: 'flood', targetType: 'user', targetId: userId, userId, data: { what } });
    throw new RateLimitError(Math.max(1, await this.redis.client.ttl(key)));
  }

  /** The organizer wrote a landing; long after it happened is worth a look. */
  async landingWritten(tournamentId: string, organizerId: string, landing: Date): Promise<void> {
    if (!(await this.config.get()).catchResults) return;
    const late = minutesLate(landing, new Date());
    if (late) {
      await this.flag({
        kind: 'result',
        targetType: 'tournament',
        targetId: tournamentId,
        userId: organizerId,
        data: { what: 'late', minutes: late },
      });
    }
  }

  /** The organizer changed a landing; by more than an hour is worth a look. */
  async landingChanged(tournamentId: string, organizerId: string, flightId: string): Promise<void> {
    if (!(await this.config.get()).catchResults) return;
    const c = await this.prisma.flightChange.findFirst({ where: { flightId, action: 'edit' }, orderBy: { createdAt: 'desc' } });
    if (!c?.oldLanding || !c.newLanding || Math.abs(c.newLanding.getTime() - c.oldLanding.getTime()) <= LATE_MS) return;
    await this.flag({
      kind: 'result',
      targetType: 'tournament',
      targetId: tournamentId,
      userId: organizerId,
      data: { what: 'changed', change_id: c.id },
    });
  }

  async signedIn(userId: string, deviceId: string): Promise<void> {
    if (!(await this.config.get()).catchDevices) return;
    const people = await this.prisma.userDevice.findMany({
      where: { deviceId, user: { deletedAt: null } },
      distinct: ['userId'],
      orderBy: { createdAt: 'asc' },
      select: { userId: true },
    });
    if (people.length <= PEOPLE_PER_PHONE) return;
    const targetId = people[0].userId; // the first account stands for the phone
    const seen = await this.prisma.safetyFlag.findFirst({
      where: { kind: 'devices', targetId, status: { not: 'open' } },
      orderBy: { createdAt: 'desc' },
      select: { data: true },
    });
    // The SuperAdmin has already decided about these accounts.
    if (((seen?.data as { people?: string[] } | null)?.people?.length ?? 0) >= people.length) return;
    await this.flag({
      kind: 'devices',
      targetType: 'user',
      targetId,
      userId,
      data: { people: people.map((p) => p.userId) },
    });
  }

  private async isBot(userId: string): Promise<boolean> {
    return !!(await this.prisma.user.findUnique({ where: { id: userId }, select: { isBot: true } }))?.isBot;
  }

  /** One open flag per thing and reason; again only counts. Never stops what the person was doing. */
  private async flag(f: Flag): Promise<void> {
    try {
      if (await this.isBot(f.userId)) return;
      const data = f.data ?? Prisma.JsonNull;
      const like = { kind: f.kind, targetType: f.targetType, targetId: f.targetId };
      // Every changed landing is looked at on its own.
      const open =
        f.data?.what === 'changed'
          ? null
          : await this.prisma.safetyFlag.findFirst({
              where: { ...like, status: 'open', ...(f.data?.what === 'late' && { data: { path: ['what'], equals: 'late' } }) },
              select: { id: true },
            });
      if (open) {
        await this.prisma.safetyFlag.update({
          where: { id: open.id },
          data: { userId: f.userId, count: { increment: 1 }, text: f.text, data },
        });
      } else {
        await this.prisma.safetyFlag.create({ data: { ...f, data } });
      }
    } catch (e) {
      this.logger.error(`could not flag ${f.kind} by ${f.userId}: ${(e as Error).message}`);
    }
  }
}
