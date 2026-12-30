import { Injectable } from '@nestjs/common';
import { Ad, AdsConfig, Prisma } from '@prisma/client';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { RedisService } from '../../shared/redis/redis.service';
import { EmitService } from '../../shared/socket/emit.service';
import { ConflictError, NotFoundError } from '../../shared/errors/common-errors';
import { GoogleAds, googleAdsForApp, GoogleAdsPatch, mergeGoogleAds, readGoogleAds, sharedUnit } from './google-ads';

export type AdsSettings = Omit<AdsConfig, 'id' | 'updatedAt' | 'google'>;
export type AdInput = Pick<Ad, 'title' | 'body' | 'imageUrl' | 'linkUrl' | 'buttonText' | 'active' | 'startsAt' | 'endsAt'>;

const CACHE_MS = 30_000;
/** The same person looking again within this time is not counted again. */
const COUNT_AGAIN_SEC = 3600;

/** The SuperAdmin's own ads, and where Google's (AdMob) show. An own ad comes first. */
@Injectable()
export class AdsService {
  private cached?: { value: { config: AdsConfig; google: GoogleAds; ads: Ad[] }; at: number };

  constructor(
    private readonly prisma: PrismaService,
    private readonly redis: RedisService,
    private readonly emit: EmitService,
  ) {}

  /** What a phone needs to show ads by itself. */
  async forApp() {
    const { config: c, google, ads } = await this.read();
    const now = Date.now();
    const running = c.enabled ? ads.filter((a) => a.active && !(a.startsAt && +a.startsAt > now) && !(a.endsAt && +a.endsAt <= now)) : [];
    const on = running.length > 0;
    return {
      /** One ad after this many posts; 0 is none. */
      posts_gap: on && c.betweenPosts ? c.postsGap : 0,
      tournament_list: on && c.tournamentList,
      tournament_page: on && c.tournamentPage,
      full_screen_per_day: on && c.fullScreen ? c.fullScreenPerDay : 0,
      app_open: on && c.appOpen,
      items: running.map((a) => ({
        id: a.id,
        title: a.title,
        body: a.body,
        image_url: a.imageUrl,
        link_url: a.linkUrl,
        button_text: a.buttonText,
      })),
      google: c.enabled
        ? googleAdsForApp(google, {
            postsGap: c.betweenPosts ? c.postsGap : 0,
            tournamentList: c.tournamentList,
            ownAppOpen: on && c.appOpen,
          })
        : null,
    };
  }

  async count(userId: string, id: string, what: 'view' | 'click'): Promise<void> {
    const first = await this.redis.client.set(`ad:${what}:${id}:${userId}`, '1', 'EX', COUNT_AGAIN_SEC, 'NX');
    if (!first) return;
    const field = what === 'view' ? 'viewCount' : 'clickCount';
    await this.prisma.ad.updateMany({ where: { id, deletedAt: null }, data: { [field]: { increment: 1 } } });
  }

  // ---- panel ----
  async overview() {
    this.cached = undefined;
    return this.read();
  }

  async saveSettings(adminId: string, own: Partial<AdsSettings>, googlePatch?: GoogleAdsPatch): Promise<void> {
    let google: GoogleAds | undefined;
    if (googlePatch) {
      google = mergeGoogleAds((await this.overview()).google, googlePatch);
      const shared = sharedUnit(google);
      if (shared) throw new ConflictError(`The same ID is used for ${shared.map((k) => k.replace(/_/g, ' ')).join(' and ')}. Each kind of ad has its own.`);
    }
    const patch = { ...own, ...(google && { google }) };
    await this.prisma.adsConfig.upsert({ where: { id: 1 }, create: { id: 1, ...patch }, update: patch });
    await this.changed(adminId, 'settings', 'ads', 'ads', JSON.stringify({ ...own, ...(googlePatch && { google: googlePatch }) }));
  }

  async create(adminId: string, input: AdInput): Promise<{ id: string }> {
    const { id } = await this.prisma.ad.create({ data: input, select: { id: true } });
    await this.changed(adminId, 'add', 'ad', id);
    return { id };
  }

  async update(adminId: string, id: string, patch: Partial<AdInput>): Promise<void> {
    await this.mustExist(id);
    await this.prisma.ad.update({ where: { id }, data: patch });
    await this.changed(adminId, 'edit', 'ad', id);
  }

  async remove(adminId: string, id: string): Promise<void> {
    await this.mustExist(id);
    await this.prisma.ad.update({ where: { id }, data: { deletedAt: new Date() } });
    await this.changed(adminId, 'delete', 'ad', id);
  }

  private async mustExist(id: string): Promise<void> {
    if (!(await this.prisma.ad.count({ where: { id, deletedAt: null } }))) throw new NotFoundError('ad');
  }

  private async read() {
    if (this.cached && Date.now() - this.cached.at < CACHE_MS) return this.cached.value;
    const [config, ads] = await Promise.all([
      this.prisma.adsConfig.upsert({ where: { id: 1 }, create: { id: 1 }, update: {} }),
      this.prisma.ad.findMany({ where: { deletedAt: null }, orderBy: { createdAt: 'desc' } }),
    ]);
    this.cached = { value: { config, google: readGoogleAds(config.google), ads }, at: Date.now() };
    return this.cached.value;
  }

  private async changed(
    adminId: string,
    action: Prisma.AdminActionLogUncheckedCreateInput['action'],
    targetType: 'ad' | 'ads',
    targetId: string,
    note?: string,
  ): Promise<void> {
    this.cached = undefined;
    await this.prisma.adminActionLog.create({ data: { adminId, action, targetType, targetId, note } });
    this.emit.toAll('app.status', {});
  }
}
