import { Inject, Injectable } from '@nestjs/common';
import { AUTH_REPOSITORY, DeviceInput, IAuthRepository, UserRecord } from './auth.repository';
import { JwtService } from '../../../shared/auth/jwt.service';
import { SessionsService } from '../../../shared/auth/sessions.service';
import { Err, Ok, Result } from '../../../shared/result/result';
import { ConflictError, TextNotAllowedError, UnauthenticatedError } from '../../../shared/errors/common-errors';
import { SafetyService } from '../../safety/safety.service';

export interface CompleteSignupCommand {
  onboardingToken: string;
  displayName: string;
  username: string;
  languageCode: string;
  photoUrl?: string;
  timezone?: string;
  device: DeviceInput;
}

export interface CompleteSignupResult {
  user: UserRecord;
  sessionToken: string;
  expiresAt: Date;
}

@Injectable()
export class CompleteSignupUseCase {
  constructor(
    @Inject(AUTH_REPOSITORY) private readonly repo: IAuthRepository,
    private readonly jwt: JwtService,
    private readonly sessions: SessionsService,
    private readonly safety: SafetyService,
  ) {}

  async execute(cmd: CompleteSignupCommand): Promise<Result<CompleteSignupResult>> {
    let identity;
    try {
      identity = this.jwt.verifyOnboarding(cmd.onboardingToken);
    } catch {
      return Err(new UnauthenticatedError('Invalid or expired onboarding token'));
    }

    if (await this.repo.usernameTaken(cmd.username.toLowerCase())) {
      return Err(new ConflictError('Username already taken', 'username'));
    }

    if (await this.safety.check(`${cmd.displayName}\n${cmd.username}`)) return Err(new TextNotAllowedError());

    const user = await this.repo.createUserWithDefaults(
      {
        provider: identity.provider as 'google' | 'apple',
        providerId: identity.providerId,
        email: identity.email,
        displayName: cmd.displayName,
        username: cmd.username,
        languageCode: cmd.languageCode,
        photoUrl: cmd.photoUrl,
        timezone: cmd.timezone,
      },
      cmd.device,
    );

    // the device row id for sid
    const deviceRowId = await this.repo.upsertDevice(user.id, cmd.device);
    await this.safety.signedIn(user.id, cmd.device.deviceId);
    const { token, jti, expiresAt } = this.jwt.sign({
      sub: user.id,
      sid: deviceRowId,
      role: user.role,
      scope: 'session',
    });
    await this.sessions.cache(jti, user);

    return Ok({ user, sessionToken: token, expiresAt });
  }
}
