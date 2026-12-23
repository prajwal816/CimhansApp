import { randomBytes } from 'node:crypto';
import {
  type IdentityProvider,
  type ProviderAccount,
  type VerifiedIdentity,
} from '../../src/core/auth/identity';

/**
 * Test-only identity provider: issue() returns an opaque token that verifyIdToken() maps back to
 * the identity, so tests choose sign-in time, second factor and email state. Signature checks
 * are tested in firebase-identity-provider.spec.ts and against the Auth emulator.
 */
export class FakeIdentityProvider implements IdentityProvider {
  private readonly identities = new Map<string, VerifiedIdentity>();
  /** Subjects whose sessions were revoked, in order. */
  readonly revokedSubjects: string[] = [];

  issue(identity: Partial<VerifiedIdentity> & Pick<VerifiedIdentity, 'subject'>): string {
    // Shaped like a JWT (three dot-separated parts), as the bearer parser expects.
    const token = ['test', randomBytes(24).toString('base64url'), 'unsigned'].join('.');
    this.identities.set(token, {
      email: null,
      emailVerified: true,
      authTime: new Date(Math.floor(Date.now() / 1000) * 1000),
      secondFactor: null,
      ...identity,
    });
    return token;
  }

  verifyIdToken(token: string): Promise<VerifiedIdentity | null> {
    return Promise.resolve(this.identities.get(token) ?? null);
  }

  revokeSessions(subject: string): Promise<void> {
    this.revokedSubjects.push(subject);
    return Promise.resolve();
  }

  /** Sign-in accounts that findAccount() knows (the bootstrap command looks them up). */
  readonly accounts = new Map<string, ProviderAccount>();

  findAccount(subject: string): Promise<ProviderAccount | null> {
    return Promise.resolve(this.accounts.get(subject) ?? null);
  }
}

/** Auth subjects of the synthetic users in database/seed/dev (see fixtures.ts for their ids). */
export const subjects = {
  superAdmin: 'dev-super-admin',
  frontDesk: 'dev-front-desk',
  clinicAdmin: 'dev-clinic-admin',
  clinicalDirector: 'dev-clinical-director',
  speechTherapist: 'dev-speech-therapist',
  traineeTherapist: 'dev-trainee-therapist',
  parentOne: 'dev-parent-one',
  parentTwo: 'dev-parent-two',
  parentThree: 'dev-parent-three',
} as const;
