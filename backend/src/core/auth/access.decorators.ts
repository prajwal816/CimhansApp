import { SetMetadata } from '@nestjs/common';
import { type PermissionKey } from './permissions';

/**
 * Every route declares exactly one access policy. A route without one is refused (deny by
 * default). A method-level policy replaces the controller-level one.
 */
export const ACCESS_POLICY = 'cimhans:access-policy';

export type AccessPolicy =
  | { readonly kind: 'public' }
  | { readonly kind: 'authenticated' }
  | { readonly kind: 'permissions'; readonly permissions: readonly PermissionKey[] };

/** No sign-in needed (health checks, public clinic information). */
export const Public = () => SetMetadata(ACCESS_POLICY, { kind: 'public' } satisfies AccessPolicy);

/** Any signed-in, active user (e.g. GET /me). */
export const AuthenticatedOnly = () =>
  SetMetadata(ACCESS_POLICY, { kind: 'authenticated' } satisfies AccessPolicy);

/**
 * The user needs every listed permission. Relationship checks (which patient) still happen in
 * the service through AccessPolicy, because they depend on data.
 */
export const RequirePermissions = (...permissions: [PermissionKey, ...PermissionKey[]]) =>
  SetMetadata(ACCESS_POLICY, { kind: 'permissions', permissions } satisfies AccessPolicy);
