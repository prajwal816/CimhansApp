/**
 * Who signed in, as stated by a verified ID token. Only these claims are used: account type,
 * roles and permissions always come from PostgreSQL, never from token claims (C1).
 */
export interface VerifiedIdentity {
  /** The identity provider's user id (Firebase uid), matched against users.auth_subject. */
  readonly subject: string;
  readonly email: string | null;
  readonly emailVerified: boolean;
  /**
   * When the user last proved who they are (sign-in or re-authentication). Refreshing a token
   * keeps it, so tokens_valid_after is compared with this, not with the issue time.
   */
  readonly authTime: Date;
  /** The second factor this sign-in used (e.g. 'phone', 'totp'), or null. */
  readonly secondFactor: string | null;
}

/** A sign-in account as the identity provider keeps it (used by the bootstrap command). */
export interface ProviderAccount {
  readonly subject: string;
  readonly email: string | null;
  readonly emailVerified: boolean;
  readonly disabled: boolean;
}

export const IDENTITY_PROVIDER = Symbol('IDENTITY_PROVIDER');

export interface IdentityProvider {
  /** The identity in a valid ID token, or null when the token is invalid or expired. */
  verifyIdToken(token: string): Promise<VerifiedIdentity | null>;
  /** Revokes the user's refresh tokens at the provider (sign out everywhere, deactivation). */
  revokeSessions(subject: string): Promise<void>;
  /** The provider's account with this id, or null when there is none. */
  findAccount(subject: string): Promise<ProviderAccount | null>;
}
