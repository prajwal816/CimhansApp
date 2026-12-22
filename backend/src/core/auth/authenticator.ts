import { Injectable } from '@nestjs/common';
import { type AuthenticatedUser, type RequestContext } from './authenticated-user';

export const AUTHENTICATOR = Symbol('AUTHENTICATOR');

export interface Authenticator {
  /** The signed-in user, or null when the request has no valid credentials. */
  authenticate(request: RequestContext): Promise<AuthenticatedUser | null>;
}

/**
 * Milestone 01: no identity provider is connected yet, so every request that is not public is
 * answered with 401. Milestone 02 replaces this with Firebase ID-token verification that loads
 * the user, status and permissions from PostgreSQL.
 */
@Injectable()
export class NoIdentityProviderAuthenticator implements Authenticator {
  authenticate(): Promise<null> {
    return Promise.resolve(null);
  }
}
