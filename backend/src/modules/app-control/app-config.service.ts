import { Injectable } from '@nestjs/common';
import { AppConfig, Prisma } from '@prisma/client';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { EmitService } from '../../shared/socket/emit.service';
import { UnprocessableError } from '../../shared/errors/common-errors';
import { compareVersions } from './app-status';
import type { FeatureName } from './feature.guard';

const CACHE_MS = 10_000;

/** The one row set under App control in the panel. */
@Injectable()
export class AppConfigService {
  private cached?: { row: AppConfig; at: number };

  constructor(
    private readonly prisma: PrismaService,
    private readonly emit: EmitService,
  ) {}

  async get(): Promise<AppConfig> {
    if (this.cached && Date.now() - this.cached.at < CACHE_MS) return this.cached.row;
    const row = await this.prisma.appConfig.upsert({ where: { id: 1 }, create: { id: 1 }, update: {} });
    this.cached = { row, at: Date.now() };
    return row;
  }

  async features(): Promise<Record<FeatureName, boolean>> {
    const c = await this.get();
    return {
      posting: c.allowPosting,
      chat: c.allowChat,
      tournaments: c.allowTournaments,
      go_live: c.allowGoLive,
      signups: c.allowSignups,
    };
  }

  async update(adminId: string, patch: Prisma.AppConfigUpdateInput): Promise<AppConfig> {
    this.cached = undefined;
    const next = { ...(await this.get()), ...patch } as AppConfig;
    // Forcing a version nobody can install yet would lock everyone out.
    this.checkVersions('android', next.androidMin, next.androidLatest, next.forceUpdate);
    this.checkVersions('ios', next.iosMin, next.iosLatest, next.forceUpdate);

    const [row] = await this.prisma.$transaction([
      this.prisma.appConfig.update({ where: { id: 1 }, data: patch }),
      this.prisma.adminActionLog.create({
        data: { adminId, action: 'settings', targetType: 'app', targetId: 'app', note: JSON.stringify(patch) },
      }),
    ]);
    this.cached = { row, at: Date.now() };
    this.emit.toAll('app.status', {});
    return row;
  }

  private checkVersions(platform: string, min: string | null, latest: string | null, force: boolean): void {
    const field = `${platform}_min`;
    if (min && latest && (compareVersions(min, latest) ?? 0) > 0) {
      throw new UnprocessableError('The oldest allowed version is newer than the newest version', {
        [field]: `must be ${latest} or older`,
      });
    }
    if (force && min && !latest) {
      throw new UnprocessableError('Set the newest version before forcing an update', { [field]: 'newest is missing' });
    }
  }
}
