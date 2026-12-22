import { SetMetadata } from '@nestjs/common';
import { type PermissionKey } from './permissions';

/**
 * Every route declares exactly one access policy. A route without one is refused (deny by
 * default). A method-level policy replaces the controller-level one.
 */
export const ACCESS_POLICY = 'cimhans:access-policy';

export type AccessPolicy =
  | { readonly kind: 'public' }
  | { readonly kind: 'identity_token' }
  | { readonly kind: 'authenticated' }
  | { readonly kind: 'permissions'; readonly permissions: readonly PermissionKey[] };

/** No sign-in needed (health checks, public clinic information). */
export const Public = () => SetMetadata(ACCESS_POLICY, { kind: 'public' } satisfies AccessPolicy);

/**
 * A valid ID token whose subject has no account yet. Only POST /auth/register-parent and
 * POST /auth/accept-invitation may use it (04-api-spec.md §6; a test enumerates the routes).
 */
export const IdentityTokenOnly = () =>
  SetMetadata(ACCESS_POLICY, { kind: 'identity_token' } satisfies AccessPolicy);

/** Any signed-in, active user (e.g. GET /me). */
export const AuthenticatedOnly = () =>
  SetMetadata(ACCESS_POLICY, { kind: 'authenticated' } satisfies AccessPolicy);

/**
 * The user needs every listed permission. Relationship checks (which patient) still happen in
 * the service through AccessPolicy, because they depend on data.
 */
export const RequirePermissions = (...permissions: [PermissionKey, ...PermissionKey[]]) =>
  SetMetadata(ACCESS_POLICY, { kind: 'permissions', permissions } satisfies AccessPolicy);

export const MFA_NOT_REQUIRED = 'cimhans:mfa-not-required';
export const CONSENT_NOT_REQUIRED = 'cimhans:consent-not-required';
export const RECENT_SIGN_IN = 'cimhans:recent-sign-in';

/** Step-up: sensitive actions need a sign-in within this time (AUTH-10). */
export const RECENT_SIGN_IN_MAX_AGE_MS = 5 * 60 * 1000;

/**
 * Staff (therapist and admin accounts) may call this route before they have a second factor.
 * Only GET /me and POST /me/sign-out-everywhere (a test enumerates the routes); everything else
 * needs a sign-in with a second factor (AUTH-04, C4).
 */
export const MfaNotRequired = () => SetMetadata(MFA_NOT_REQUIRED, true);

/** Reachable while required consents are pending: only /me… routes (a test checks the paths). */
export const ConsentNotRequired = () => SetMetadata(CONSENT_NOT_REQUIRED, true);

/** The user must have signed in within RECENT_SIGN_IN_MAX_AGE_MS (step-up, SU in 04-api-spec). */
export const RequireRecentSignIn = () => SetMetadata(RECENT_SIGN_IN, true);
