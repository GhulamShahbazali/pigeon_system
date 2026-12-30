import { CanActivate, ExecutionContext, Injectable } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { Request } from 'express';
import { JwtService } from './jwt.service';
import { PrismaService } from '../prisma/prisma.service';
import { RedisService } from '../redis/redis.service';
import { ALLOW_SUSPENDED_KEY, IS_PUBLIC_KEY, SCOPE_KEY, ROLES_KEY, AuthUser } from './decorators';
import { AccountSuspendedError, ForbiddenError, UnauthenticatedError } from '../errors/common-errors';
import { SessionsService } from './sessions.service';
import { SuspensionState, suspendedNow } from './suspension';

@Injectable()
export class AuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly jwt: JwtService,
    private readonly prisma: PrismaService,
    private readonly redis: RedisService,
    private readonly sessions: SessionsService,
  ) {}

  async canActivate(ctx: ExecutionContext): Promise<boolean> {
    const isPublic = this.reflector.getAllAndOverride<boolean>(IS_PUBLIC_KEY, [
      ctx.getHandler(),
      ctx.getClass(),
    ]);
    if (isPublic) return true;

    const req = ctx.switchToHttp().getRequest<Request>();
    const header = req.headers.authorization;
    if (!header?.startsWith('Bearer ')) throw new UnauthenticatedError('Missing token');

    let claims;
    try {
      claims = this.jwt.verify(header.slice(7));
    } catch {
      throw new UnauthenticatedError('Invalid or expired token');
    }

    const requiredScope =
      this.reflector.getAllAndOverride<string>(SCOPE_KEY, [ctx.getHandler(), ctx.getClass()]) ??
      'session';
    if (claims.scope !== requiredScope) throw new UnauthenticatedError('Wrong token scope');

    const user = await this.loadUser(claims.sub, claims.jti, claims.iat);
    if (!user) throw new UnauthenticatedError('Account not found');

    const suspended = suspendedNow(user);
    if (
      suspended &&
      !this.reflector.getAllAndOverride<boolean>(ALLOW_SUSPENDED_KEY, [ctx.getHandler(), ctx.getClass()])
    ) {
      throw new AccountSuspendedError(user.suspendedUntil);
    }

    const authUser: AuthUser = {
      id: user.id,
      role: user.role,
      isSuspended: suspended,
      deviceId: claims.sid,
      jti: claims.jti,
      scope: claims.scope,
    };
    (req as any).user = authUser;

    const roles = this.reflector.getAllAndOverride<string[]>(ROLES_KEY, [
      ctx.getHandler(),
      ctx.getClass(),
    ]);
    if (roles?.length && !roles.includes(authUser.role)) {
      throw new ForbiddenError('Insufficient role');
    }
    return true;
  }

  private async loadUser(
    userId: string,
    jti: string,
    issuedAt: number | undefined,
  ): Promise<({ id: string; role: string } & SuspensionState) | null> {
    const cacheKey = `session:${jti}`;
    const cached = await this.redis.client.hgetall(cacheKey);
    if (cached && cached.id) {
      return {
        id: cached.id,
        role: cached.role,
        isSuspended: cached.is_suspended === '1',
        suspendedUntil: cached.suspended_until ? new Date(cached.suspended_until) : null,
      };
    }
    if (await this.sessions.isRevoked(userId, issuedAt)) return null;
    const user = await this.prisma.user.findFirst({
      where: { id: userId, deletedAt: null },
      select: { id: true, role: true, isSuspended: true, suspendedUntil: true },
    });
    if (!user) return null;
    await this.sessions.cache(jti, user);
    return user;
  }
}
