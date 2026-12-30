import { Body, Controller, Delete, Get, HttpCode, Param, ParseUUIDPipe, Post, Query } from '@nestjs/common';
import { BroadcastKind } from '@prisma/client';
import { z } from 'zod';
import { AuthUser, CurrentUser, Roles } from '../../shared/auth/decorators';
import { ZodValidationPipe } from '../../shared/pipes/zod-validation.pipe';
import { count, oneOf } from '../../shared/validation/query';
import { ActivityLogService, LOG_KINDS } from './activity-log.service';
import { AUDIENCES, BroadcastInput, BroadcastsService } from './broadcasts.service';
import { OverviewService } from './overview.service';
import { RECORD_FILTERS, RecordsAdminService } from './records-admin.service';

const text = (max: number) => z.string().trim().max(max).nullish().transform((v) => v || null);

const AudienceSchema = z
  .object({ who: z.enum(AUDIENCES), value: z.string().trim().max(10).optional() })
  .refine((a) => a.who !== 'country' || /^[A-Z]{2}$/.test(a.value ?? ''), { message: 'choose a country', path: ['value'] })
  .refine((a) => a.who !== 'platform' || a.value === 'android' || a.value === 'ios', { message: 'choose a phone', path: ['value'] });
const OpensSchema = z.discriminatedUnion('type', [
  z.object({ type: z.enum(['tournament', 'post']), value: z.string().uuid('choose what opens') }),
  z.object({ type: z.literal('link'), value: z.string().trim().max(500).regex(/^https:\/\/\S+$/, 'must start with https://') }),
]);
const BroadcastSchema = z.object({
  kind: z.nativeEnum(BroadcastKind),
  title: text(80),
  body: text(500),
  strict: z.boolean().default(false),
  audience: AudienceSchema,
  opens: OpensSchema.nullish(),
  send_at: z.string().datetime({ offset: true }).nullish(),
});
const TrySchema = BroadcastSchema.extend({ username: z.string().trim().min(1).max(60) });

const toInput = (b: z.infer<typeof BroadcastSchema>): BroadcastInput => ({
  kind: b.kind,
  title: b.title,
  body: b.body,
  strict: b.strict,
  audience: b.audience,
  opens: b.opens ?? null,
  sendAt: b.send_at ? new Date(b.send_at) : null,
});

@Roles('superadmin')
@Controller('admin')
export class AdminController {
  constructor(
    private readonly overview: OverviewService,
    private readonly records: RecordsAdminService,
    private readonly log: ActivityLogService,
    private readonly broadcasts: BroadcastsService,
  ) {}

  @Get('overview')
  async dashboard() {
    return { data: await this.overview.get() };
  }

  @Get('log')
  activity(@Query('kind') kind?: string, @Query('offset') o?: string, @Query('limit') l?: string) {
    return this.log.list(oneOf(kind, LOG_KINDS, 'all'), count(o, 0, 1e6), count(l, 50, 100) || 50);
  }

  @Get('records')
  recordList(@Query('filter') f?: string, @Query('q') q?: string, @Query('offset') o?: string, @Query('limit') l?: string) {
    const search = q?.trim().slice(0, 100) || undefined;
    return this.records.list(oneOf(f, RECORD_FILTERS, 'live'), search, count(o, 0, 1e6), count(l, 30, 100) || 30);
  }

  @Post('records/:id/end')
  @HttpCode(204)
  endRecord(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.records.end(u.id, id);
  }

  @Delete('records/:id')
  @HttpCode(204)
  deleteRecord(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.records.remove(u.id, id);
  }

  @Get('broadcasts')
  sent(@Query('offset') o?: string, @Query('limit') l?: string) {
    return this.broadcasts.list(count(o, 0, 1e6), count(l, 20, 100) || 20);
  }

  @Get('broadcasts/countries')
  async countries() {
    return { data: await this.broadcasts.countries() };
  }

  @Post('broadcasts/reach')
  @HttpCode(200)
  async reach(@Body(new ZodValidationPipe(AudienceSchema)) b: z.infer<typeof AudienceSchema>) {
    return { data: await this.broadcasts.reach(b) };
  }

  @Post('broadcasts')
  async send(@CurrentUser() u: AuthUser, @Body(new ZodValidationPipe(BroadcastSchema)) b: z.infer<typeof BroadcastSchema>) {
    return { data: await this.broadcasts.create(u.id, toInput(b)) };
  }

  @Post('broadcasts/try')
  @HttpCode(204)
  tryOn(@Body(new ZodValidationPipe(TrySchema)) b: z.infer<typeof TrySchema>) {
    return this.broadcasts.tryOn(b.username, toInput(b));
  }

  @Post('broadcasts/:id/cancel')
  @HttpCode(204)
  cancel(@CurrentUser() u: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.broadcasts.cancel(u.id, id);
  }
}
