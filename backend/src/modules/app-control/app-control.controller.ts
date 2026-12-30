import { Body, Controller, Get, HttpCode, Param, ParseUUIDPipe, Patch, Post, Query } from '@nestjs/common';
import { AppConfig } from '@prisma/client';
import { z } from 'zod';
import { AllowSuspended, AuthUser, CurrentUser, Public, Roles } from '../../shared/auth/decorators';
import { PrismaService } from '../../shared/prisma/prisma.service';
import { ZodValidationPipe } from '../../shared/pipes/zod-validation.pipe';
import { AppConfigService } from './app-config.service';
import { AppStatusService } from './app-status.service';
import { Platform } from './app-status';

/** An empty box in the panel means "not set". */
const text = (max: number) => z.string().trim().max(max).nullable().transform((v) => v || null);
const version = z
  .string()
  .trim()
  .regex(/^(\d+\.\d+(\.\d+)?)?$/, 'must look like 1.2.3')
  .nullable()
  .transform((v) => v || null);
const link = z
  .string()
  .trim()
  .max(500)
  .refine((v) => !v || /^https:\/\/\S+$/.test(v), 'must start with https://')
  .nullable()
  .transform((v) => v || null);

const PatchSchema = z
  .object({
    android_latest: version,
    android_min: version,
    ios_latest: version,
    ios_min: version,
    android_store_url: link,
    ios_store_url: link,
    suggest_update: z.boolean(),
    force_update: z.boolean(),
    update_message: text(500),
    maintenance: z.boolean(),
    maintenance_message: text(500),
    notice_on: z.boolean(),
    notice_text: text(300),
    support_whatsapp: text(30),
    privacy_url: link,
    terms_url: link,
    allow_posting: z.boolean(),
    allow_chat: z.boolean(),
    allow_tournaments: z.boolean(),
    allow_go_live: z.boolean(),
    allow_signups: z.boolean(),
  })
  .partial()
  .strict();

const camel = (k: string) => k.replace(/_(\w)/g, (_, c: string) => c.toUpperCase());
const snake = (k: string) => k.replace(/[A-Z]/g, (c) => `_${c.toLowerCase()}`);
const rename = (o: object, f: (k: string) => string) =>
  Object.fromEntries(Object.entries(o).map(([k, v]) => [f(k), v]));
const toConfig = ({ id: _id, ...c }: AppConfig) => rename(c, snake);

const platformOf = (p?: string): Platform => (p === 'ios' ? 'ios' : 'android');

@Controller()
export class AppControlController {
  constructor(
    private readonly config: AppConfigService,
    private readonly status: AppStatusService,
    private readonly prisma: PrismaService,
  ) {}

  @Public()
  @Get('app/status')
  visitor(@Query('platform') p?: string, @Query('version') v?: string) {
    return this.status.forVisitor(platformOf(p), v ?? null);
  }

  @AllowSuspended()
  @Get('app/me/status')
  mine(@CurrentUser() u: AuthUser, @Query('platform') p?: string, @Query('version') v?: string) {
    return this.status.forUser(u.id, platformOf(p), v ?? null);
  }

  @AllowSuspended()
  @Post('app/notices/:id/ack')
  @HttpCode(204)
  ack(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.status.acknowledge(u.id, id);
  }

  @Roles('superadmin')
  @Get('admin/app-config')
  async read() {
    const [config, versions] = await Promise.all([
      this.config.get(),
      this.prisma.userDevice.groupBy({ by: ['deviceType', 'appVersion'], _count: true }),
    ]);
    return {
      ...toConfig(config),
      versions: versions
        .map((v) => ({ platform: v.deviceType, version: v.appVersion, phones: v._count }))
        .sort((a, b) => b.phones - a.phones),
    };
  }

  @Roles('superadmin')
  @Patch('admin/app-config')
  async patch(@CurrentUser() u: AuthUser, @Body(new ZodValidationPipe(PatchSchema)) b: z.infer<typeof PatchSchema>) {
    return toConfig(await this.config.update(u.id, rename(b, camel)));
  }
}
