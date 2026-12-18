import { type Request } from 'express';
import { type PermissionKey } from './permissions';

export type AccountType = 'parent' | 'therapist' | 'admin';

/** The signed-in user, loaded from PostgreSQL on every request (never from token claims). */
export interface AuthenticatedUser {
  readonly id: string;
  readonly accountType: AccountType;
  readonly permissions: ReadonlySet<PermissionKey>;
  /** When the user last proved their identity; sensitive actions need a recent sign-in. */
  readonly authenticatedAt: Date;
}

export interface RequestContext extends Request {
  requestId?: string;
  user?: AuthenticatedUser;
}
