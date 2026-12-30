import { Inject, Injectable } from '@nestjs/common';
import { AUTH_REPOSITORY, DeviceInput, IAuthRepository, UserRecord } from './auth.repository';
import { FirebaseVerifierAdapter } from '../data/adapters/firebase-verifier.adapter';
import { JwtService } from '../../../shared/auth/jwt.service';
import { SessionsService } from '../../../shared/auth/sessions.service';
import { AccountDeletedError } from '../../../shared/errors/common-errors';
import { Err, Ok, Result } from '../../../shared/result/result';
import { SafetyService } from '../../safety/safety.service';

export interface SignInCommand {
  idToken: string;
  device: DeviceInput;
}

export type SignInResult =
  | { status: 'new'; tempToken: string; expiresAt: Date }
  | { status: 'returning'; user: UserRecord; sessionToken: string; expiresAt: Date };

@Injectable()
export class SignInUseCase {
  constructor(
    @Inject(AUTH_REPOSITORY) private readonly repo: IAuthRepository,
    private readonly firebase: FirebaseVerifierAdapter,
    private readonly jwt: JwtService,
    private readonly sessions: SessionsService,
    private readonly safety: SafetyService,
  ) {}

  async execute(cmd: SignInCommand): Promise<Result<SignInResult>> {
    const identity = await this.firebase.verify(cmd.idToken);
    const user = await this.repo.findByProvider(identity.provider, identity.providerId);

    if (!user) {
      if (await this.repo.isDeleted(identity.provider, identity.providerId)) {
        return Err(new AccountDeletedError());
      }
      const { token, expiresAt } = this.jwt.signOnboarding(identity);
      return Ok({ status: 'new', tempToken: token, expiresAt });
    }

    const deviceRowId = await this.repo.upsertDevice(user.id, cmd.device);
    await this.repo.touchActive(user.id);
    await this.safety.signedIn(user.id, cmd.device.deviceId);
    const { token, jti, expiresAt } = this.jwt.sign({
      sub: user.id,
      sid: deviceRowId,
      role: user.role,
      scope: 'session',
    });
    await this.sessions.cache(jti, user);
    return Ok({ status: 'returning', user, sessionToken: token, expiresAt });
  }
}
