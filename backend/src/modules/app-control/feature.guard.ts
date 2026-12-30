import { CanActivate, ExecutionContext, Injectable, SetMetadata } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { AuthUser } from '../../shared/auth/decorators';
import { FeatureOffError } from '../../shared/errors/common-errors';
import { AppConfigService } from './app-config.service';

export type FeatureName = 'posting' | 'chat' | 'tournaments' | 'go_live' | 'signups';

const FEATURE_KEY = 'feature';

interface FeatureRule {
  name: FeatureName;
  when?: (body: any) => boolean;
}

/** Refuse this route while [name] is off in the panel; [when] limits it to some requests. */
export const Feature = (name: FeatureName, when?: FeatureRule['when']) =>
  SetMetadata(FEATURE_KEY, { name, when } satisfies FeatureRule);

/** Runs after AuthGuard. The SuperAdmin is never held back. */
@Injectable()
export class FeatureGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly config: AppConfigService,
  ) {}

  async canActivate(ctx: ExecutionContext): Promise<boolean> {
    const rule = this.reflector.get<FeatureRule | undefined>(FEATURE_KEY, ctx.getHandler());
    if (!rule) return true;
    const req = ctx.switchToHttp().getRequest<{ user?: AuthUser; body?: unknown }>();
    if (req.user?.role === 'superadmin' || (rule.when && !rule.when(req.body))) return true;
    if (!(await this.config.features())[rule.name]) throw new FeatureOffError(rule.name);
    return true;
  }
}
