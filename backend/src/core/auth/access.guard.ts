import { type CanActivate, type ExecutionContext, Inject, Injectable, Logger } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import {
  ACCESS_POLICY,
  type AccessPolicy,
  CONSENT_NOT_REQUIRED,
  MFA_NOT_REQUIRED,
  RECENT_SIGN_IN,
  RECENT_SIGN_IN_MAX_AGE_MS,
} from './access.decorators';
import { AuthErrors } from './auth-errors';
import { type RequestContext } from './authenticated-user';
import { AUTHENTICATOR, type Authenticator } from './authenticator';

/**
 * Global guard: authentication and role permissions for every route (02-architecture.md §4.2).
 * In order: policy declared → valid token → account exists and is active, tokens not revoked →
 * staff second factor → consents accepted → permissions → recent sign-in for step-up routes.
 * Relationship checks (which patient) follow in the services.
 */
@Injectable()
export class AccessGuard implements CanActivate {
  private readonly logger = new Logger(AccessGuard.name);

  constructor(
    private readonly reflector: Reflector,
    @Inject(AUTHENTICATOR) private readonly authenticator: Authenticator,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const targets = [context.getHandler(), context.getClass()];
    const policy = this.reflector.getAllAndOverride<AccessPolicy | undefined>(ACCESS_POLICY, targets);
    if (!policy) {
      this.logger.error(
        `${context.getClass().name}.${context.getHandler().name} declares no access policy; request refused`,
      );
      throw AuthErrors.forbidden();
    }
    if (policy.kind === 'public') {
      return true;
    }

    const request = context.switchToHttp().getRequest<RequestContext>();
    const authentication = await this.authenticator.authenticate(request);
    switch (authentication.kind) {
      case 'anonymous':
      case 'revoked':
        throw AuthErrors.authenticationRequired();
      case 'inactive':
        throw AuthErrors.accountInactive();
      case 'unregistered':
        if (policy.kind !== 'identity_token') {
          throw AuthErrors.registrationRequired();
        }
        request.identity = authentication.identity;
        return true;
      case 'signed_in':
        break;
    }
    if (policy.kind === 'identity_token') {
      throw AuthErrors.alreadyRegistered();
    }

    const { identity, user } = authentication;
    request.identity = identity;
    request.user = user;
    const marked = (key: string) =>
      this.reflector.getAllAndOverride<boolean | undefined>(key, targets) === true;

    if (user.accountType !== 'parent' && !user.secondFactor && !marked(MFA_NOT_REQUIRED)) {
      throw AuthErrors.mfaRequired();
    }
    if (user.hasPendingConsents && !marked(CONSENT_NOT_REQUIRED)) {
      throw AuthErrors.consentRequired();
    }
    if (policy.kind === 'permissions' && !policy.permissions.every((key) => user.permissions.has(key))) {
      throw AuthErrors.forbidden();
    }
    if (marked(RECENT_SIGN_IN) && Date.now() - user.authenticatedAt.getTime() > RECENT_SIGN_IN_MAX_AGE_MS) {
      throw AuthErrors.reauthenticationRequired();
    }
    return true;
  }
}
