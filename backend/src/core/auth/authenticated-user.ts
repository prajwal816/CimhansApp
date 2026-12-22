import { type Request } from 'express';
import { type VerifiedIdentity } from './identity';
import { type PermissionKey } from './permissions';

export type AccountType = 'parent' | 'therapist' | 'admin';

export const ACCOUNT_TYPES: readonly AccountType[] = ['parent', 'therapist', 'admin'];

/** The signed-in user, loaded from PostgreSQL on every request (never from token claims). */
export interface AuthenticatedUser {
  readonly id: string;
  readonly accountType: AccountType;
  /** Role keys, for display; access decisions use permissions. */
  readonly roles: readonly string[];
  readonly permissions: ReadonlySet<PermissionKey>;
  /** When the user last proved their identity; sensitive actions need a recent sign-in. */
  readonly authenticatedAt: Date;
  /** This sign-in used a second factor. Staff need one for all but a few routes (AUTH-04). */
  readonly secondFactor: boolean;
  /** Required consent documents await acceptance (consent gate, AUTH-14). */
  readonly hasPendingConsents: boolean;
}

export interface RequestContext extends Request {
  requestId?: string;
  /** The verified token: set on every route that is not public, also before an account exists. */
  identity?: VerifiedIdentity;
  user?: AuthenticatedUser;
}
