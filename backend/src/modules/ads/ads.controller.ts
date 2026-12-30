import { Body, Controller, Delete, Get, HttpCode, Param, ParseUUIDPipe, Patch, Post } from '@nestjs/common';
import { Ad } from '@prisma/client';
import { z } from 'zod';
import { AuthUser, CurrentUser, Roles } from '../../shared/auth/decorators';
import { ZodValidationPipe } from '../../shared/pipes/zod-validation.pipe';
import { mediaUrl } from '../../shared/validation/media-url';
import { GoogleAdsPatch } from './google-ads';
import { AdInput, AdsService, AdsSettings } from './ads.service';

const SettingsSchema = z
  .object({
    enabled: z.boolean(),
    between_posts: z.boolean(),
    posts_gap: z.number().int().min(3).max(50),
    tournament_list: z.boolean(),
    tournament_page: z.boolean(),
    full_screen: z.boolean(),
    full_screen_per_day: z.number().int().min(1).max(10),
    app_open: z.boolean(),
    google: GoogleAdsPatch,
  })
  .partial()
  .strict();

const text = (max: number) => z.string().trim().max(max).nullish().transform((v) => v || null);
const time = z.string().datetime({ offset: true }).nullish().transform((v) => (v ? new Date(v) : null));
const AdSchema = z
  .object({
    title: z.string().trim().min(1, 'is empty').max(60),
    body: text(140),
    image_url: mediaUrl().nullish().transform((v) => v || null),
    link_url: z
      .string()
      .trim()
      .max(500)
      .refine((v) => !v || /^https:\/\/\S+$/.test(v), 'must start with https://')
      .nullish()
      .transform((v) => v || null),
    button_text: text(24),
    active: z.boolean().default(true),
    starts_at: time,
    ends_at: time,
  })
  .refine((a) => !a.starts_at || !a.ends_at || a.ends_at > a.starts_at, { message: 'is before the start', path: ['ends_at'] });

const toInput = (b: z.infer<typeof AdSchema>): AdInput => ({
  title: b.title,
  body: b.body,
  imageUrl: b.image_url,
  linkUrl: b.link_url,
  buttonText: b.button_text,
  active: b.active,
  startsAt: b.starts_at,
  endsAt: b.ends_at,
});
const toSettings = (b: Omit<z.infer<typeof SettingsSchema>, 'google'>): Partial<AdsSettings> =>
  Object.fromEntries(Object.entries(b).map(([k, v]) => [k.replace(/_(\w)/g, (_, c: string) => c.toUpperCase()), v]));
const toRow = (a: Ad) => ({
  id: a.id,
  title: a.title,
  body: a.body,
  image_url: a.imageUrl,
  link_url: a.linkUrl,
  button_text: a.buttonText,
  active: a.active,
  starts_at: a.startsAt?.toISOString() ?? null,
  ends_at: a.endsAt?.toISOString() ?? null,
  view_count: a.viewCount,
  click_count: a.clickCount,
});

@Controller()
export class AdsController {
  constructor(private readonly ads: AdsService) {}

  @Post('ads/:id/view')
  @HttpCode(204)
  view(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.ads.count(u.id, id, 'view');
  }

  @Post('ads/:id/click')
  @HttpCode(204)
  click(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.ads.count(u.id, id, 'click');
  }

  @Roles('superadmin')
  @Get('admin/ads')
  async overview() {
    const { config: c, google, ads } = await this.ads.overview();
    return {
      data: {
        settings: {
          enabled: c.enabled,
          between_posts: c.betweenPosts,
          posts_gap: c.postsGap,
          tournament_list: c.tournamentList,
          tournament_page: c.tournamentPage,
          full_screen: c.fullScreen,
          full_screen_per_day: c.fullScreenPerDay,
          app_open: c.appOpen,
          google,
        },
        ads: ads.map(toRow),
      },
    };
  }

  @Roles('superadmin')
  @Patch('admin/ads/settings')
  @HttpCode(204)
  settings(
    @CurrentUser() u: AuthUser,
    @Body(new ZodValidationPipe(SettingsSchema)) { google, ...own }: z.infer<typeof SettingsSchema>,
  ) {
    return this.ads.saveSettings(u.id, toSettings(own), google);
  }

  @Roles('superadmin')
  @Post('admin/ads')
  async create(@CurrentUser() u: AuthUser, @Body(new ZodValidationPipe(AdSchema)) b: z.infer<typeof AdSchema>) {
    return { data: await this.ads.create(u.id, toInput(b)) };
  }

  /** The whole ad, as the form sends it. */
  @Roles('superadmin')
  @Patch('admin/ads/:id')
  @HttpCode(204)
  update(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string, @Body(new ZodValidationPipe(AdSchema)) b: z.infer<typeof AdSchema>) {
    return this.ads.update(u.id, id, toInput(b));
  }

  @Roles('superadmin')
  @Delete('admin/ads/:id')
  @HttpCode(204)
  remove(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.ads.remove(u.id, id);
  }
}
