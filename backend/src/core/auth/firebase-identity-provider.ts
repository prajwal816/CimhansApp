import { randomUUID } from 'node:crypto';
import { Inject, Injectable, Logger, type OnApplicationShutdown } from '@nestjs/common';
import { type App, applicationDefault, deleteApp, initializeApp } from 'firebase-admin/app';
import { type Auth, type DecodedIdToken, FirebaseAuthError, getAuth } from 'firebase-admin/auth';
import { APP_CONFIG } from '../config/config.module';
import { type AppConfig } from '../config/env';
import { type IdentityProvider, type ProviderAccount, type VerifiedIdentity } from './identity';

/** Tolerated clock difference between the identity provider and this server. */
const CLOCK_SKEW_SECONDS = 60;

/**
 * Converts a token firebase-admin has verified (signature with Google's rotating public keys,
 * algorithm, key id, audience and issuer = the configured project, expiry, subject) and adds
 * the checks it leaves out: issue and sign-in times must not lie in the future, and the sign-in
 * must precede the issue. Exported for tests.
 */
export function toVerifiedIdentity(decoded: DecodedIdToken, nowSeconds: number): VerifiedIdentity | null {
  const { auth_time: authTime, iat } = decoded;
  if (
    !Number.isInteger(authTime) ||
    !Number.isInteger(iat) ||
    authTime > iat ||
    iat > nowSeconds + CLOCK_SKEW_SECONDS
  ) {
    return null;
  }
  return {
    subject: decoded.sub,
    email: typeof decoded.email === 'string' ? decoded.email : null,
    emailVerified: decoded.email_verified === true,
    authTime: new Date(authTime * 1000),
    secondFactor:
      typeof decoded.firebase.sign_in_second_factor === 'string'
        ? decoded.firebase.sign_in_second_factor
        : null,
  };
}

/**
 * Firebase Authentication (decision D3, proposed). In staging and production firebase-admin
 * uses Application Default Credentials (Cloud Run's service account; M10); no key file exists.
 * With FIREBASE_AUTH_EMULATOR_HOST set (local and test only, enforced by env.ts) it talks to the
 * Auth emulator and accepts the emulator's unsigned tokens.
 */
@Injectable()
export class FirebaseIdentityProvider implements IdentityProvider, OnApplicationShutdown {
  private readonly logger = new Logger(FirebaseIdentityProvider.name);
  private readonly app: App;
  private readonly auth: Auth;

  constructor(@Inject(APP_CONFIG) config: AppConfig) {
    const emulator = config.FIREBASE_AUTH_EMULATOR_HOST !== undefined;
    // A named app per instance: tests and the API may create several in one process.
    this.app = initializeApp(
      { projectId: config.FIREBASE_PROJECT_ID, ...(emulator ? {} : { credential: applicationDefault() }) },
      `cimhans-care-${randomUUID()}`,
    );
    this.auth = getAuth(this.app);
  }

  async verifyIdToken(token: string): Promise<VerifiedIdentity | null> {
    let decoded: DecodedIdToken;
    try {
      decoded = await this.auth.verifyIdToken(token);
    } catch (error) {
      if (error instanceof FirebaseAuthError) {
        // Invalid, expired or foreign tokens, and failures to fetch Google's keys (which
        // firebase-admin reports the same way): refused either way. Never log the token.
        this.logger.debug(`ID token refused (${error.code})`);
        return null;
      }
      throw error;
    }
    return toVerifiedIdentity(decoded, Math.floor(Date.now() / 1000));
  }

  async revokeSessions(subject: string): Promise<void> {
    await this.auth.revokeRefreshTokens(subject);
  }

  async findAccount(subject: string): Promise<ProviderAccount | null> {
    try {
      const user = await this.auth.getUser(subject);
      return {
        subject: user.uid,
        email: user.email ?? null,
        emailVerified: user.emailVerified,
        disabled: user.disabled,
      };
    } catch (error) {
      if (
        error instanceof FirebaseAuthError &&
        (error.code === 'auth/user-not-found' || error.code === 'auth/invalid-uid')
      ) {
        return null;
      }
      throw error;
    }
  }

  async onApplicationShutdown(): Promise<void> {
    await deleteApp(this.app);
  }
}
