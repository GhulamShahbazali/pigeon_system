import { Body, Controller, Get, HttpCode, Param, Patch, Post, Query } from '@nestjs/common';
import { SafetyConfig, SafetyStep } from '@prisma/client';
import { z } from 'zod';
import { AuthUser, CurrentUser, Roles } from '../../shared/auth/decorators';
import { ZodValidationPipe } from '../../shared/pipes/zod-validation.pipe';
import { count, oneOf } from '../../shared/validation/query';
import { SafetyConfigService } from '../safety/safety-config.service';
import { SAFETY_ACTIONS, SAFETY_TABS, SafetyAction, SafetyAdminService } from './safety-admin.service';

const step = z.nativeEnum(SafetyStep);
const SettingsSchema = z
  .object({
    catch_betting: z.boolean(),
    catch_abuse: z.boolean(),
    catch_illegal: z.boolean(),
    catch_results: z.boolean(),
    catch_devices: z.boolean(),
    catch_flood: z.boolean(),
    words: z
      .array(z.string().trim().toLowerCase().min(3).max(40).regex(/\p{L}/u, 'must have a letter'))
      .max(200)
      .transform((w) => [...new Set(w)]),
    first_step: step,
    second_step: step,
    third_step: step,
    ask_before_block: z.boolean(),
  })
  .partial();
const ActSchema = z.object({ block: z.boolean().default(false) });
const CaseId = z.string().regex(/^(flag:[0-9a-f-]{36}|report:(post|tournament|user|message|record):[0-9a-f-]{36})$/);

const toSettings = (c: SafetyConfig) => ({
  catch_betting: c.catchBetting,
  catch_abuse: c.catchAbuse,
  catch_illegal: c.catchIllegal,
  catch_results: c.catchResults,
  catch_devices: c.catchDevices,
  catch_flood: c.catchFlood,
  words: c.words,
  first_step: c.firstStep,
  second_step: c.secondStep,
  third_step: c.thirdStep,
  ask_before_block: c.askBeforeBlock,
});

@Roles('superadmin')
@Controller('admin/safety')
export class SafetyAdminController {
  constructor(
    private readonly safety: SafetyAdminService,
    private readonly config: SafetyConfigService,
  ) {}

  @Get()
  list(@Query('tab') tab?: string, @Query('offset') offset?: string, @Query('limit') limit?: string) {
    return this.safety.list(oneOf(tab, SAFETY_TABS, 'waiting'), count(offset, 0, 1e6), count(limit, 20, 50) || 20);
  }

  @Get('settings')
  async settings() {
    return { data: toSettings(await this.config.get()) };
  }

  @Patch('settings')
  async save(@CurrentUser() u: AuthUser, @Body(new ZodValidationPipe(SettingsSchema)) b: z.infer<typeof SettingsSchema>) {
    const row = await this.config.update(u.id, {
      catchBetting: b.catch_betting,
      catchAbuse: b.catch_abuse,
      catchIllegal: b.catch_illegal,
      catchResults: b.catch_results,
      catchDevices: b.catch_devices,
      catchFlood: b.catch_flood,
      words: b.words,
      firstStep: b.first_step,
      secondStep: b.second_step,
      thirdStep: b.third_step,
      askBeforeBlock: b.ask_before_block,
    });
    return { data: toSettings(row) };
  }

  @Post(':id/:action')
  @HttpCode(200)
  async act(
    @CurrentUser() u: AuthUser,
    @Param('id', new ZodValidationPipe(CaseId)) id: string,
    @Param('action', new ZodValidationPipe(z.enum(SAFETY_ACTIONS))) action: SafetyAction,
    @Body(new ZodValidationPipe(ActSchema)) b: z.infer<typeof ActSchema>,
  ) {
    return { data: await this.safety.act(u.id, id, action, b.block) };
  }
}
