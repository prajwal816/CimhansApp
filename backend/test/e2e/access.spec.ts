import { Controller, Get, Post, Req } from '@nestjs/common';
import request from 'supertest';
import {
  AuthenticatedOnly,
  ConsentNotRequired,
  IdentityTokenOnly,
  MfaNotRequired,
  RequirePermissions,
  RequireRecentSignIn,
} from '../../src/core/auth/access.decorators';
import { type RequestContext } from '../../src/core/auth/authenticated-user';
import { type VerifiedIdentity } from '../../src/core/auth/identity';
import { subjects } from '../helpers/fake-identity-provider';
import { users } from '../helpers/fixtures';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

/** Routes that exist only in this test, one per policy and marker. */
@Controller('access-probe')
class AccessProbeController {
  @IdentityTokenOnly()
  @Post('register')
  register(@Req() req: RequestContext) {
    return { subject: req.identity?.subject ?? null, user: req.user?.id ?? null };
  }

  @AuthenticatedOnly()
  @Get('signed-in')
  signedIn(@Req() req: RequestContext) {
    return { userId: req.user?.id, roles: req.user?.roles };
  }

  @AuthenticatedOnly()
  @MfaNotRequired()
  @ConsentNotRequired()
  @Get('before-mfa')
  beforeMfa() {
    return { reached: true };
  }

  @AuthenticatedOnly()
  @ConsentNotRequired()
  @Get('before-consent')
  beforeConsent() {
    return { reached: true };
  }

  @RequirePermissions('audit.view')
  @Get('audit')
  audit() {
    return { reached: true };
  }

  @RequirePermissions('roles.manage')
  @RequireRecentSignIn()
  @Post('sensitive')
  sensitive() {
    return { reached: true };
  }
}

const MINUTE = 60_000;
const ago = (ms: number) => new Date(Math.floor((Date.now() - ms) / 1000) * 1000);

describe('Access pipeline (tokens, accounts, MFA, consent, permissions, step-up)', () => {
  let t: TestDatabase;
  let api: TestApp;

  /** A token for a synthetic user; staff sign in with a second factor unless told otherwise. */
  const tokenFor = (subject: string, identity: Partial<VerifiedIdentity> = {}) =>
    api.identities.issue({ subject, secondFactor: subject.includes('parent') ? null : 'totp', ...identity });
  const get = (path: string, token?: string) => {
    const call = request(api.server).get(`/api/v1/access-probe/${path}`);
    return token ? call.set('Authorization', `Bearer ${token}`) : call;
  };
  const post = (path: string, token: string) =>
    request(api.server).post(`/api/v1/access-probe/${path}`).set('Authorization', `Bearer ${token}`);
  const expectProblem = (response: request.Response, status: number, code: string) => {
    expect(response.status).toBe(status);
    expect(response.headers['content-type']).toMatch(/^application\/problem\+json/);
    expect(response.body).toMatchObject({ status, code });
  };

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
    api = await createTestApp(t.db, { controllers: [AccessProbeController] });
  });
  afterAll(async () => {
    await api?.close();
    await t?.close();
  });

  it('answers 401 with a Bearer challenge without a valid token', async () => {
    for (const response of [
      await get('signed-in'),
      await get('signed-in', 'not-a-jwt'),
      await get('signed-in', 'aaaa.bbbb.cccc'),
    ]) {
      expectProblem(response, 401, 'authentication_required');
      expect(response.headers['www-authenticate']).toBe('Bearer');
    }
    const lowercase = await request(api.server)
      .get('/api/v1/access-probe/signed-in')
      .set('Authorization', `bearer ${tokenFor(subjects.parentOne)}`);
    expectProblem(lowercase, 401, 'authentication_required');
  });

  it('lets a token without an account reach only the identity-token routes', async () => {
    const token = tokenFor('sample-new-user', { email: 'new.parent@example.com' });
    expectProblem(await get('signed-in', token), 403, 'registration_required');
    const registered = await post('register', token);
    expect(registered.status).toBe(201);
    expect(registered.body).toEqual({ subject: 'sample-new-user', user: null });
  });

  it('refuses the identity-token routes once an account exists', async () => {
    expectProblem(await post('register', tokenFor(subjects.parentOne)), 409, 'already_registered');
  });

  it('loads account type and roles from the database', async () => {
    const response = await get('signed-in', tokenFor(subjects.parentOne));
    expect(response.status).toBe(200);
    expect(response.body).toEqual({ userId: users.parentOne, roles: ['parent'] });
  });

  it('turns away suspended accounts on their next request', async () => {
    const token = tokenFor(subjects.frontDesk);
    expect((await get('signed-in', token)).status).toBe(200);
    await t.db.query("update users set status = 'suspended' where id = $1", [users.frontDesk]);
    try {
      expectProblem(await get('signed-in', token), 401, 'account_inactive');
      expectProblem(await post('register', token), 401, 'account_inactive');
    } finally {
      await t.db.query("update users set status = 'active' where id = $1", [users.frontDesk]);
    }
    expect((await get('signed-in', token)).status).toBe(200);
  });

  it('refuses tokens from sign-ins before "sign out everywhere"', async () => {
    const before = tokenFor(subjects.parentOne, { authTime: ago(60 * MINUTE) });
    const sameSecond = tokenFor(subjects.parentOne, { authTime: ago(0) });
    await t.db.query("update users set tokens_valid_after = date_trunc('second', now()) where id = $1", [
      users.parentOne,
    ]);
    try {
      expectProblem(await get('signed-in', before), 401, 'authentication_required');
      expect((await get('signed-in', sameSecond)).status).toBe(200);
    } finally {
      await t.db.query('update users set tokens_valid_after = null where id = $1', [users.parentOne]);
    }
  });

  it('lets staff without a second factor reach only the routes marked for it', async () => {
    for (const subject of [subjects.clinicAdmin, subjects.speechTherapist]) {
      const token = tokenFor(subject, { secondFactor: null });
      expectProblem(await get('signed-in', token), 403, 'mfa_required');
      expectProblem(await get('before-consent', token), 403, 'mfa_required');
      expect((await get('before-mfa', token)).status).toBe(200);
    }
    // Parents may opt in to a second factor, but do not need one.
    expect((await get('signed-in', tokenFor(subjects.parentOne, { secondFactor: null }))).status).toBe(200);
  });

  it('holds back users with pending consents, except on the routes marked for it', async () => {
    const token = tokenFor(subjects.parentTwo);
    expectProblem(await get('signed-in', token), 403, 'consent_required');
    expect((await get('before-consent', token)).status).toBe(200);
    expect((await get('before-mfa', token)).status).toBe(200);
  });

  it('requires every permission of the route', async () => {
    expectProblem(await get('audit', tokenFor(subjects.clinicAdmin)), 403, 'forbidden');
    expectProblem(await get('audit', tokenFor(subjects.parentOne)), 403, 'forbidden');
    expect((await get('audit', tokenFor(subjects.superAdmin))).status).toBe(200);
  });

  it('applies role changes on the next request', async () => {
    const token = tokenFor(subjects.clinicAdmin);
    expectProblem(await get('audit', token), 403, 'forbidden');
    await t.db.query(
      "insert into user_roles (user_id, role_id, granted_by) select $1, id, $2 from roles where key = 'super_admin'",
      [users.clinicAdmin, users.superAdmin],
    );
    try {
      expect((await get('audit', token)).status).toBe(200);
    } finally {
      await t.db.query(
        "delete from user_roles where user_id = $1 and role_id = (select id from roles where key = 'super_admin')",
        [users.clinicAdmin],
      );
    }
    expectProblem(await get('audit', token), 403, 'forbidden');
  });

  it('requires a recent sign-in for step-up routes', async () => {
    const stale = tokenFor(subjects.superAdmin, { authTime: ago(6 * MINUTE) });
    expectProblem(await post('sensitive', stale), 401, 'reauthentication_required');
    expect((await post('sensitive', tokenFor(subjects.superAdmin, { authTime: ago(MINUTE) }))).status).toBe(
      201,
    );
    // Missing permissions are reported before asking anyone to sign in again.
    expectProblem(
      await post('sensitive', tokenFor(subjects.clinicAdmin, { authTime: ago(6 * MINUTE) })),
      403,
      'forbidden',
    );
  });
});
