import { DomainError } from './domain-error';

export class NotFoundError extends DomainError {
  readonly code = 'not_found';
  readonly httpStatus = 404;
  constructor(entity = 'resource') {
    super(`${entity} not found`);
  }
}

export class ForbiddenError extends DomainError {
  readonly code = 'forbidden';
  readonly httpStatus = 403;
  constructor(message = 'Not allowed') {
    super(message);
  }
}

export class BlockedError extends DomainError {
  readonly code = 'blocked';
  readonly httpStatus = 403;
  constructor() {
    super('Blocked');
  }
}

/** The app shows these details as a screen the person cannot close. */
export class AccountSuspendedError extends DomainError {
  readonly code = 'account_suspended';
  readonly httpStatus = 403;
  constructor(until: Date | null) {
    super(until ? 'This account is suspended' : 'This account is blocked');
    this.details = { until: until?.toISOString() ?? null };
  }
}

export class AccountDeletedError extends DomainError {
  readonly code = 'account_deleted';
  readonly httpStatus = 403;
  constructor() {
    super('This account was deleted');
  }
}

/** Switched off in the panel under App control. */
export class FeatureOffError extends DomainError {
  readonly code = 'feature_off';
  readonly httpStatus = 403;
  constructor(feature: string) {
    super('This is turned off right now');
    this.details = { feature };
  }
}

/** The safety check did not let this text through (panel, Safety). */
export class TextNotAllowedError extends DomainError {
  readonly code = 'text_not_allowed';
  readonly httpStatus = 422;
  constructor() {
    super('This text is not allowed on PigeonFly');
  }
}

export class ConflictError extends DomainError {
  readonly code = 'conflict';
  readonly httpStatus = 409;
  constructor(message = 'Conflict', field?: string) {
    super(message);
    if (field) this.details = { fields: { [field]: message } };
  }
}

export class UnprocessableError extends DomainError {
  readonly code = 'unprocessable';
  readonly httpStatus = 422;
  constructor(message: string, fields?: Record<string, string>) {
    super(message);
    if (fields) this.details = { fields };
  }
}

export class UnauthenticatedError extends DomainError {
  readonly code = 'unauthenticated';
  readonly httpStatus = 401;
  constructor(message = 'Not authenticated') {
    super(message);
  }
}

export class RateLimitError extends DomainError {
  readonly code = 'rate_limited';
  readonly httpStatus = 429;
  constructor(public readonly retryAfterSeconds: number) {
    super('Too many requests');
    this.details = { retry_after: retryAfterSeconds };
  }
}
