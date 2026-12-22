import type request from 'supertest';
import { Api, expectProblem } from '../helpers/api';
import { subjects } from '../helpers/fake-identity-provider';
import { createTestApp, type TestApp } from '../helpers/test-app';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

/** Client addresses from the documentation range 203.0.113.0/24 (RFC 5737). */
const client = (n: number) => `203.0.113.${n}`;

/** Low limits; TRUST_PROXY makes X-Forwarded-For the client address, as behind Cloud Run. */
const LIMITS = {
  RATE_LIMIT_PER_IP: '8',
  RATE_LIMIT_AUTH_PER_IP: '3',
  RATE_LIMIT_PER_USER: '5',
  TRUST_PROXY: 'true',
};

describe('Rate limits (AUTH-12)', () => {
  let t: TestDatabase;
  let testApp: TestApp | undefined;

  /** A new app, so each test starts with empty counters. */
  const start = async () => {
    await testApp?.close();
    testApp = await createTestApp(t.db, { env: LIMITS });
    return new Api(testApp);
  };
  const from = (address: string, call: request.Test) => call.set('X-Forwarded-For', address);
  const expectLimited = (response: request.Response) => {
    expectProblem(response, 429, 'rate_limited');
    expect(Number(response.headers['retry-after'])).toBeGreaterThanOrEqual(1);
    expect(Number(response.headers['retry-after'])).toBeLessThanOrEqual(60);
  };

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference', 'dev'] });
  });
  afterAll(async () => {
    await testApp?.close();
    await t?.close();
  });

  it('limits each client address on every route, with Retry-After', async () => {
    const api = await start();
    for (let i = 0; i < 8; i += 1) {
      expect((await from(client(1), api.get('/health/live'))).status).toBe(200);
    }
    expectLimited(await from(client(1), api.get('/health/live')));
    expectLimited(await from(client(1), api.get('/me', api.token(subjects.parentOne))));
    // Other clients are not affected.
    expect((await from(client(2), api.get('/health/live'))).status).toBe(200);
  });

  it('counts requests before their token is checked, so floods of invalid tokens are limited', async () => {
    const api = await start();
    for (let i = 0; i < 8; i += 1) {
      expectProblem(await from(client(1), api.get('/me', 'aaaa.bbbb.cccc')), 401, 'authentication_required');
    }
    expectLimited(await from(client(1), api.get('/me', 'aaaa.bbbb.cccc')));
  });

  it('limits /auth/* much more strictly', async () => {
    const api = await start();
    for (let i = 0; i < 3; i += 1) {
      expectProblem(
        await from(client(1), api.post('/auth/register-parent', undefined, {})),
        401,
        'authentication_required',
      );
    }
    expectLimited(await from(client(1), api.post('/auth/accept-invitation', undefined, {})));
    // The address may still use other routes (4 of its 8 requests used).
    expect((await from(client(1), api.get('/health/live'))).status).toBe(200);
    expectProblem(
      await from(client(2), api.post('/auth/register-parent', undefined, {})),
      401,
      'authentication_required',
    );
  });

  it('limits each signed-in user, from whatever address', async () => {
    const api = await start();
    const token = api.token(subjects.parentOne);
    for (let n = 10; n < 15; n += 1) {
      expect((await from(client(n), api.get('/me', token))).status).toBe(200);
    }
    expectLimited(await from(client(15), api.get('/me', token)));
    // Other users are not affected.
    expect((await from(client(15), api.get('/me', api.token(subjects.parentTwo)))).status).toBe(200);
  });
});
