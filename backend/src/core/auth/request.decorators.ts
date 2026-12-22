import { createParamDecorator, type ExecutionContext } from '@nestjs/common';
import { type AuditOrigin, auditOriginOf } from '../audit/audit.service';
import { type AuthenticatedUser, type RequestContext } from './authenticated-user';
import { type VerifiedIdentity } from './identity';

const requestOf = (context: ExecutionContext) => context.switchToHttp().getRequest<RequestContext>();

/** The signed-in user. Only for routes whose policy requires an account (not Public). */
export const CurrentUser = createParamDecorator(
  (_data: unknown, context: ExecutionContext): AuthenticatedUser => {
    const user = requestOf(context).user;
    if (!user) {
      throw new Error('CurrentUser is used on a route without a signed-in user');
    }
    return user;
  },
);

/** The verified token. Only for routes that are not Public (also @IdentityTokenOnly routes). */
export const CurrentIdentity = createParamDecorator(
  (_data: unknown, context: ExecutionContext): VerifiedIdentity => {
    const identity = requestOf(context).identity;
    if (!identity) {
      throw new Error('CurrentIdentity is used on a route without a verified token');
    }
    return identity;
  },
);

/** Actor, request id and client address for audit entries. */
export const RequestOrigin = createParamDecorator((_data: unknown, context: ExecutionContext): AuditOrigin =>
  auditOriginOf(requestOf(context)),
);
