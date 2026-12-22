import { Inject, Injectable } from '@nestjs/common';
import { sql } from 'kysely';
import { DATABASE, type Database } from '../database/database';
import { first, qb } from '../database/query';
import { type AccountType, type AuthenticatedUser, type RequestContext } from './authenticated-user';
import { IDENTITY_PROVIDER, type IdentityProvider, type VerifiedIdentity } from './identity';
import { PERMISSIONS, type PermissionKey } from './permissions';

export const AUTHENTICATOR = Symbol('AUTHENTICATOR');

/** The outcome of checking a request's credentials. The guard turns it into allow or refuse. */
export type Authentication =
  /** No credentials, or credentials that are not valid. */
  | { readonly kind: 'anonymous' }
  /** A valid token whose subject has no account yet (registration, invitation acceptance). */
  | { readonly kind: 'unregistered'; readonly identity: VerifiedIdentity }
  /** The account exists but is not active (suspended, deactivated, pending). */
  | { readonly kind: 'inactive'; readonly identity: VerifiedIdentity }
  /** The token belongs to a sign-in before "sign out everywhere" or a deactivation. */
  | { readonly kind: 'revoked'; readonly identity: VerifiedIdentity }
  | { readonly kind: 'signed_in'; readonly identity: VerifiedIdentity; readonly user: AuthenticatedUser };

export interface Authenticator {
  authenticate(request: RequestContext): Promise<Authentication>;
}

/** Firebase ID tokens are JWTs of about 1 KB; emulator tokens end with an empty signature. */
const BEARER = /^Bearer ([A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]*)$/;
const MAX_TOKEN_LENGTH = 8192;
const KNOWN_PERMISSIONS: ReadonlySet<string> = new Set(PERMISSIONS);

export function bearerToken(request: Pick<RequestContext, 'headers'>): string | null {
  const header = request.headers.authorization;
  if (typeof header !== 'string' || header.length > MAX_TOKEN_LENGTH + 7) {
    return null;
  }
  return BEARER.exec(header)?.[1] ?? null;
}

/**
 * Loads the account for a token's subject in one query: status, account type, roles,
 * permissions and whether consents are pending. Nothing is cached: every request sees the
 * current state, so suspension, deactivation, "sign out everywhere" and role changes apply on
 * the next request (C1, C2, AUTH-07, AUTH-09).
 */
function accountQuery(subject: string) {
  return qb
    .selectFrom('users as u')
    .select([
      'u.id',
      'u.account_type',
      'u.status',
      'u.tokens_valid_after',
      sql<string[]>`array(
        select distinct r.key from user_roles ur join roles r on r.id = ur.role_id
        where ur.user_id = u.id order by r.key)`.as('roles'),
      sql<string[]>`array(
        select distinct p.key from user_roles ur
        join role_permissions rp on rp.role_id = ur.role_id
        join permissions p on p.id = rp.permission_id
        where ur.user_id = u.id order by p.key)`.as('permissions'),
      sql<boolean>`exists (select 1 from pending_consent_documents(u.id))`.as('has_pending_consents'),
    ])
    .where('u.auth_provider', '=', 'firebase')
    .where('u.auth_subject', '=', subject);
}

@Injectable()
export class TokenAuthenticator implements Authenticator {
  constructor(
    @Inject(IDENTITY_PROVIDER) private readonly identities: IdentityProvider,
    @Inject(DATABASE) private readonly db: Database,
  ) {}

  async authenticate(request: RequestContext): Promise<Authentication> {
    const token = bearerToken(request);
    const identity = token ? await this.identities.verifyIdToken(token) : null;
    if (!identity) {
      return { kind: 'anonymous' };
    }
    const account = await first(this.db, accountQuery(identity.subject));
    if (!account) {
      return { kind: 'unregistered', identity };
    }
    if (account.status !== 'active') {
      return { kind: 'inactive', identity };
    }
    // tokens_valid_after is stored in whole seconds, like auth_time: a sign-in in the same
    // second as the revocation stays valid (the same rule as Firebase's own revocation check).
    if (account.tokens_valid_after && identity.authTime < account.tokens_valid_after) {
      return { kind: 'revoked', identity };
    }
    return {
      kind: 'signed_in',
      identity,
      user: {
        id: account.id,
        accountType: account.account_type as AccountType,
        roles: account.roles,
        permissions: new Set(
          account.permissions.filter((key) => KNOWN_PERMISSIONS.has(key)) as PermissionKey[],
        ),
        authenticatedAt: identity.authTime,
        secondFactor: identity.secondFactor !== null,
        hasPendingConsents: account.has_pending_consents,
      },
    };
  }
}
