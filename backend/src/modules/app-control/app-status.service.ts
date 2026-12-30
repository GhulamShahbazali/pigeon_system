import { Injectable } from '@nestjs/common';
import { AppConfig } from '@prisma/client';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { suspendedNow } from '../../shared/auth/suspension';
import { NotFoundError } from '../../shared/errors/common-errors';
import { AdsService } from '../ads/ads.service';
import { AppConfigService } from './app-config.service';
import { buildDialogs, Platform, StatusInput } from './app-status';

@Injectable()
export class AppStatusService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly config: AppConfigService,
    private readonly ads: AdsService,
  ) {}

  /** Before sign-in: only what concerns everybody. */
  async forVisitor(platform: Platform, version: string | null) {
    const c = await this.config.get();
    return this.answer(c, { ...this.common(c, platform, version), suspension: null, notices: [] });
  }

  async forUser(userId: string, platform: Platform, version: string | null) {
    const [c, user, notices] = await Promise.all([
      this.config.get(),
      this.prisma.user.findUnique({ where: { id: userId }, select: { isSuspended: true, suspendedUntil: true, role: true } }),
      this.prisma.userNotice.findMany({
        where: { userId, ackedAt: null, cancelledAt: null },
        orderBy: { createdAt: 'asc' },
        select: { id: true, kind: true, title: true, body: true, strict: true },
      }),
    ]);
    const suspension =
      user && suspendedNow(user)
        ? await this.prisma.userSuspension
            .findFirst({ where: { userId, liftedAt: null }, orderBy: { createdAt: 'desc' } })
            .then((s) => ({ title: s?.title ?? null, message: s?.reason ?? null, until: user.suspendedUntil }))
        : null;
    return { ...(await this.answer(c, { ...this.common(c, platform, version), suspension, notices })), ads: await this.ads.forApp() };
  }

  /** They tapped "I understand", "OK" or "Later". */
  async acknowledge(userId: string, noticeId: string): Promise<void> {
    const done = await this.prisma.userNotice.updateMany({
      where: { id: noticeId, userId, ackedAt: null, NOT: { kind: 'update', strict: true } },
      data: { ackedAt: new Date() },
    });
    if (!done.count) {
      const known = await this.prisma.userNotice.count({ where: { id: noticeId, userId } });
      if (!known) throw new NotFoundError('notice');
    }
  }

  private common(c: AppConfig, platform: Platform, version: string | null) {
    const ios = platform === 'ios';
    return {
      maintenance: { on: c.maintenance, message: c.maintenanceMessage },
      version,
      rules: {
        latest: ios ? c.iosLatest : c.androidLatest,
        min: ios ? c.iosMin : c.androidMin,
        storeUrl: ios ? c.iosStoreUrl : c.androidStoreUrl,
        suggest: c.suggestUpdate,
        force: c.forceUpdate,
        message: c.updateMessage,
      },
    };
  }

  private async answer(c: AppConfig, input: StatusInput) {
    return {
      dialogs: buildDialogs(input),
      notice: c.noticeOn && c.noticeText ? c.noticeText : null,
      support_whatsapp: c.supportWhatsapp,
      privacy_url: c.privacyUrl,
      terms_url: c.termsUrl,
      features: await this.config.features(),
    };
  }
}
