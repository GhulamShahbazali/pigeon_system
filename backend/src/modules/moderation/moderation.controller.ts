import { Body, Controller, HttpCode, Post } from '@nestjs/common';
import { z } from 'zod';
import { AuthUser, CurrentUser } from '../../shared/auth/decorators';
import { ZodValidationPipe } from '../../shared/pipes/zod-validation.pipe';
import { SafetyAdminService } from './safety-admin.service';

const ReportSchema = z.object({
  target_type: z.enum(['post', 'tournament', 'user', 'message', 'record']),
  target_id: z.string().uuid(),
  reason: z.enum(['spam', 'abuse', 'inappropriate', 'betting', 'cheating', 'other']),
  note: z.string().max(500).optional(),
});

@Controller()
export class ModerationController {
  constructor(private readonly svc: SafetyAdminService) {}

  @Post('reports')
  @HttpCode(201)
  async report(@CurrentUser() u: AuthUser, @Body(new ZodValidationPipe(ReportSchema)) b: z.infer<typeof ReportSchema>) {
    await this.svc.report(u.id, { targetType: b.target_type, targetId: b.target_id, reason: b.reason, note: b.note });
    return { data: { ok: true } };
  }
}
