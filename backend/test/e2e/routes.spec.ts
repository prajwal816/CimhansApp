import { loadAccount } from '../../src/core/auth/account-query';
import { type AccessPolicy } from '../../src/core/auth/access.decorators';
import { ago, Api, expectProblem, MINUTE } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { listRoutes, type RouteInfo } from '../helpers/routes';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

const ZERO_UUID = '00000000-0000-4000-8000-000000000000';

const describePolicy = (policy: AccessPolicy | undefined) => {
  switch (policy?.kind) {
    case undefined:
      return 'NONE (refused)';
    case 'public':
      return 'Public';
    case 'identity_token':
      return 'Identity token only';
    case 'authenticated':
      return 'Authenticated';
    case 'permissions':
      return policy.permissions.map((key) => `\`${key}\``).join(' + ');
  }
};

function policyTable(routes: readonly RouteInfo[]): string {
  const rows = routes.map(
    (route) =>
      `| ${route.method} | \`${route.path}\` | ${describePolicy(route.policy)} | ${route.mfaNotRequired ? 'yes' : ''} | ` +
      `${route.consentNotRequired ? 'yes' : ''} | ${route.recentSignIn ? 'yes' : ''} | ` +
      `${route.strictRateLimit ? 'strict' : ''} |`,
  );
  return [
    '# Access policies by route',
    '',
    'Generated from the controllers by `npm run docs:routes` (in `backend/`); `test/e2e/routes.spec.ts`',
    'fails when this file is out of date. Do not edit it by hand. Paths are below `/api/v1`.',
    '',
    '- **Policy**: who may call the route (`docs/05-permissions.md`). Relationship checks (which',
    '  patient) follow in the services and answer `404`.',
    '- **Before MFA**: staff accounts may call it before they have a second factor.',
    '- **Consents pending**: reachable while required consent documents are not accepted.',
    '- **Step-up**: needs a sign-in within the last 5 minutes (`401 reauthentication_required`).',
    '- **Rate limit**: every route is limited per client address and per user (`429 rate_limited`',
    '  with `Retry-After`); strict routes have a much lower limit per client address.',
    '',
    '| Method | Path | Policy | Before MFA | Consents pending | Step-up | Rate limit |',
    '|---|---|---|---|---|---|---|',
    ...rows,
    '',
  ].join('\n');
}

const key = (route: RouteInfo) => `${route.method} ${route.path}`;

describe('Routes and their access policies', () => {
  let t: TestDatabase;
  let testApp: TestApp;
  let api: Api;
  let routes: RouteInfo[];
  const accounts = new Map<string, { permissions: ReadonlySet<string>; pendingConsents: boolean }>();

  const call = (route: RouteInfo, token?: string) => {
    const path = route.path.replace(/:roleKey/g, 'front_desk').replace(/:[A-Za-z]+/g, ZERO_UUID);
    switch (route.method) {
      case 'GET':
        return api.get(path, token);
      case 'POST':
        return api.post(path, token, {});
      case 'PATCH':
        return api.patch(path, token, {});
      case 'PUT':
        return api.put(path, token, {});
      case 'DELETE':
        return api.delete(path, token);
      default:
        throw new Error(`no test call for ${route.method}`);
    }
  };
  const guarded = () => routes.filter((route) => route.policy?.kind !== 'public');
  const forAccounts = () =>
    routes.filter((route) => route.policy && !['public', 'identity_token'].includes(route.policy.kind));

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    testApp = await createTestApp(t.db);
    api = new Api(testApp);
    routes = listRoutes(testApp.app);
    for (const subject of Object.values(subjects)) {
      const account = await loadAccount(t.db, { subject });
      if (!account) {
        throw new Error(`synthetic user ${subject} is missing`);
      }
      accounts.set(subject, {
        permissions: new Set(account.permissions),
        pendingConsents: account.has_pending_consents,
      });
    }
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  it('lists every route with its policy in contracts/access-policies.md', async () => {
    expect(routes.length).toBeGreaterThan(10);
    await expect(policyTable(routes)).toMatchFileSnapshot('../../../contracts/access-policies.md');
  });

  it('declares an access policy on every route', () => {
    expect(routes.filter((route) => route.policy === undefined).map(key)).toEqual([]);
  });

  it('uses @IdentityTokenOnly() only for parent registration and invitation acceptance', () => {
    expect(routes.filter((route) => route.policy?.kind === 'identity_token').map(key)).toEqual([
      'POST /auth/accept-invitation',
      'POST /auth/register-parent',
    ]);
  });

  it('lets staff without a second factor reach only GET /me and sign-out-everywhere', () => {
    expect(routes.filter((route) => route.mfaNotRequired).map(key)).toEqual([
      'GET /me',
      'POST /me/sign-out-everywhere',
    ]);
  });

  it('exempts only /me routes from the consent gate', () => {
    const exempt = routes.filter((route) => route.consentNotRequired);
    expect(exempt.length).toBeGreaterThan(0);
    expect(exempt.filter((route) => !/^\/me(\/|$)/.test(route.path)).map(key)).toEqual([]);
  });

  it('applies the strict rate limit to every /auth route', () => {
    expect(routes.filter((route) => route.strictRateLimit).map(key)).toEqual(
      routes.filter((route) => route.path.startsWith('/auth/')).map(key),
    );
    expect(routes.filter((route) => route.strictRateLimit)).toHaveLength(2);
  });

  it('requires a recent sign-in for invitations, role changes, account status changes and audit exports', () => {
    expect(routes.filter((route) => route.recentSignIn).map(key)).toEqual([
      'GET /admin/audit-logs/export',
      'POST /admin/employees/:id/account/reactivate',
      'POST /admin/employees/:id/account/suspend',
      'POST /admin/invitations',
      'POST /admin/invitations/:invitationId/revoke',
      'POST /admin/parents/:userId/deactivate',
      'POST /admin/users/:userId/deactivate',
      'POST /admin/users/:userId/roles',
      'DELETE /admin/users/:userId/roles/:roleKey',
      'POST /therapist/clinical-access/:therapistProfileId/approve',
      'POST /therapist/clinical-access/:therapistProfileId/revoke',
      'POST /therapist/staff/:userId/clinical-roles',
      'DELETE /therapist/staff/:userId/clinical-roles/:roleKey',
    ]);
  });

  it('answers 401 on every non-public route without a valid token', async () => {
    for (const route of guarded()) {
      for (const response of [await call(route), await call(route, 'aaaa.bbbb.cccc')]) {
        expectProblem(response, 401, 'authentication_required');
      }
    }
  });

  it('lets a token without an account reach nothing but the identity-token routes', async () => {
    const token = api.token('sample-unregistered', { email: 'sample.unregistered@example.com' });
    for (const route of forAccounts()) {
      expectProblem(await call(route, token), 403, 'registration_required');
    }
    for (const route of routes.filter((r) => r.policy?.kind === 'identity_token')) {
      expectProblem(await call(route, api.token(subjects.parentOne)), 409, 'already_registered');
    }
  });

  it('refuses every permission route to each account without the permission', async () => {
    let refusals = 0;
    for (const route of forAccounts()) {
      const policy = route.policy;
      if (policy?.kind !== 'permissions') {
        continue;
      }
      for (const [subject, account] of accounts) {
        if (account.pendingConsents || policy.permissions.every((p) => account.permissions.has(p))) {
          continue;
        }
        expectProblem(await call(route, api.token(subject)), 403, 'forbidden');
        refusals += 1;
      }
    }
    // Parents on staff routes, staff on parent and other staff routes: wrong account types included.
    expect(refusals).toBeGreaterThan(40);
  });

  it('holds back staff without a second factor, except on the routes marked for it', async () => {
    for (const subject of [subjects.clinicAdmin, subjects.speechTherapist]) {
      const token = api.token(subject, { secondFactor: null });
      for (const route of forAccounts().filter((r) => !r.mfaNotRequired)) {
        expectProblem(await call(route, token), 403, 'mfa_required');
      }
    }
  });

  it('holds back accounts with pending consents, except on /me routes', async () => {
    expect(accounts.get(subjects.parentTwo)?.pendingConsents).toBe(true);
    const token = api.token(subjects.parentTwo);
    for (const route of forAccounts().filter((r) => !r.consentNotRequired)) {
      expectProblem(await call(route, token), 403, 'consent_required');
    }
  });

  it('asks for a recent sign-in on step-up routes, before anything is changed', async () => {
    for (const route of routes.filter((r) => r.recentSignIn)) {
      const policy = route.policy;
      const holder = [...accounts].find(
        ([, account]) =>
          !account.pendingConsents &&
          policy?.kind === 'permissions' &&
          policy.permissions.every((p) => account.permissions.has(p)),
      );
      expect(holder, key(route)).toBeDefined();
      const stale = api.token(holder![0], { authTime: ago(6 * MINUTE) });
      expectProblem(await call(route, stale), 401, 'reauthentication_required');
    }
  });
});
