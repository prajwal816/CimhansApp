import { createServer, type Server } from 'node:http';
import { type AddressInfo } from 'node:net';
import { Logger } from '@nestjs/common';
import { type DecodedIdToken } from 'firebase-admin/auth';
import { loadConfig } from '../config/env';
import { FirebaseIdentityProvider, toVerifiedIdentity } from './firebase-identity-provider';

const PROJECT = 'demo-cimhans-care';
const now = () => Math.floor(Date.now() / 1000);

/** Claims of a Firebase ID token for a synthetic user. */
function claims(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  const issuedAt = now() - 10;
  return {
    iss: `https://securetoken.google.com/${PROJECT}`,
    aud: PROJECT,
    auth_time: issuedAt - 50,
    user_id: 'sample-user-1',
    sub: 'sample-user-1',
    iat: issuedAt,
    exp: issuedAt + 3600,
    email: 'sample.parent@example.com',
    email_verified: true,
    firebase: { identities: { email: ['sample.parent@example.com'] }, sign_in_provider: 'password' },
    ...overrides,
  };
}

/** An unsigned token, as the Firebase Auth emulator issues them. */
function unsignedToken(payload: Record<string, unknown>): string {
  const encode = (value: object) => Buffer.from(JSON.stringify(value)).toString('base64url');
  return `${encode({ alg: 'none', typ: 'JWT' })}.${encode(payload)}.`;
}

describe('toVerifiedIdentity', () => {
  const decoded = (overrides: Record<string, unknown> = {}) => claims(overrides) as unknown as DecodedIdToken;

  it('keeps only the claims the API uses', () => {
    const token = decoded({ firebase: { sign_in_provider: 'password', sign_in_second_factor: 'phone' } });
    expect(toVerifiedIdentity(token, now())).toEqual({
      subject: 'sample-user-1',
      email: 'sample.parent@example.com',
      emailVerified: true,
      authTime: new Date(token.auth_time * 1000),
      secondFactor: 'phone',
    });
    expect(toVerifiedIdentity(decoded({ email: undefined, email_verified: undefined }), now())).toMatchObject(
      {
        email: null,
        emailVerified: false,
        secondFactor: null,
      },
    );
  });

  it('refuses tokens issued in the future or signed in after they were issued', () => {
    expect(toVerifiedIdentity(decoded({ iat: now() + 3600, auth_time: now() }), now())).toBeNull();
    expect(toVerifiedIdentity(decoded({ auth_time: now() + 5, iat: now() }), now())).toBeNull();
    expect(toVerifiedIdentity(decoded({ auth_time: 'yesterday' }), now())).toBeNull();
    // A little clock difference is tolerated.
    expect(toVerifiedIdentity(decoded({ iat: now() + 30, auth_time: now() }), now())).not.toBeNull();
  });
});

describe('FirebaseIdentityProvider', () => {
  // Refusals are logged at debug level; keep the test output quiet.
  beforeAll(() => Logger.overrideLogger(false));

  describe('with the Auth emulator (unsigned tokens)', () => {
    // A stand-in for the emulator's account endpoints: in emulator mode firebase-admin looks the
    // account up on every verification (disabled accounts, revoked sessions).
    let server: Server;
    let provider: FirebaseIdentityProvider;
    const requests: { path: string; body: Record<string, unknown> }[] = [];
    let account: Record<string, unknown> | null = {};

    beforeAll(async () => {
      server = createServer((req, res) => {
        let body = '';
        req.on('data', (chunk: Buffer) => (body += chunk.toString()));
        req.on('end', () => {
          const parsed = (body ? JSON.parse(body) : {}) as Record<string, unknown>;
          requests.push({ path: req.url ?? '', body: parsed });
          res.setHeader('content-type', 'application/json');
          res.end(
            JSON.stringify(
              req.url?.endsWith(':lookup')
                ? account
                  ? { users: [account] }
                  : {}
                : { localId: parsed.localId },
            ),
          );
        });
      });
      await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
      const host = `127.0.0.1:${(server.address() as AddressInfo).port}`;
      // firebase-admin reads the variable itself; worker threads keep their own copy of env.
      process.env.FIREBASE_AUTH_EMULATOR_HOST = host;
      provider = new FirebaseIdentityProvider(
        loadConfig({ APP_ENV: 'test', DATABASE_URL: 'pglite:memory', FIREBASE_AUTH_EMULATOR_HOST: host }),
      );
    });
    beforeEach(() => {
      requests.length = 0;
      account = { localId: 'sample-user-1', email: 'sample.parent@example.com', disabled: false };
    });
    afterAll(async () => {
      await provider.onApplicationShutdown();
      delete process.env.FIREBASE_AUTH_EMULATOR_HOST;
      await new Promise((resolve) => server.close(resolve));
    });

    it('accepts a well-formed token of the configured project', async () => {
      await expect(provider.verifyIdToken(unsignedToken(claims()))).resolves.toMatchObject({
        subject: 'sample-user-1',
        emailVerified: true,
      });
      expect(requests.map((request) => request.path)).toEqual([
        `/identitytoolkit.googleapis.com/v1/projects/${PROJECT}/accounts:lookup`,
      ]);
    });

    it.each([
      ['expired', { exp: now() - 60 }],
      ['for another project', { aud: 'demo-other-project' }],
      ['from another issuer', { iss: 'https://securetoken.google.com/demo-other-project' }],
      ['without a subject', { sub: '' }],
      ['issued in the future', { iat: now() + 3600 }],
    ])('refuses a token that is %s', async (_case, overrides) => {
      await expect(provider.verifyIdToken(unsignedToken(claims(overrides)))).resolves.toBeNull();
    });

    it('refuses the tokens of a disabled account or of revoked sessions', async () => {
      account = { ...account, disabled: true };
      await expect(provider.verifyIdToken(unsignedToken(claims()))).resolves.toBeNull();
      account = { ...account, disabled: false, validSince: String(now()) };
      await expect(provider.verifyIdToken(unsignedToken(claims()))).resolves.toBeNull();
    });

    it('refuses text that is not a token', async () => {
      await expect(provider.verifyIdToken('not-a-token')).resolves.toBeNull();
    });

    it('looks an account up by its id, and answers null for an unknown one', async () => {
      account = { ...account, emailVerified: true };
      await expect(provider.findAccount('sample-user-1')).resolves.toEqual({
        subject: 'sample-user-1',
        email: 'sample.parent@example.com',
        emailVerified: true,
        disabled: false,
      });
      expect(requests).toEqual([
        {
          path: `/identitytoolkit.googleapis.com/v1/projects/${PROJECT}/accounts:lookup`,
          body: { localId: ['sample-user-1'] },
        },
      ]);
      account = null;
      await expect(provider.findAccount('sample-unknown')).resolves.toBeNull();
      // Ids the provider could never have issued are refused before any request.
      await expect(provider.findAccount('x'.repeat(200))).resolves.toBeNull();
    });

    it('revokes sessions at the provider', async () => {
      await provider.revokeSessions('sample-user-1');
      expect(requests).toEqual([
        {
          path: `/identitytoolkit.googleapis.com/v1/projects/${PROJECT}/accounts:update`,
          body: expect.objectContaining({
            localId: 'sample-user-1',
            validSince: expect.any(Number),
          }) as unknown,
        },
      ]);
    });
  });

  describe('without the emulator', () => {
    let provider: FirebaseIdentityProvider;
    beforeAll(() => {
      delete process.env.FIREBASE_AUTH_EMULATOR_HOST;
      provider = new FirebaseIdentityProvider(loadConfig({ APP_ENV: 'test', DATABASE_URL: 'pglite:memory' }));
    });
    afterAll(() => provider.onApplicationShutdown());

    it('refuses unsigned tokens before fetching any key', async () => {
      await expect(provider.verifyIdToken(unsignedToken(claims()))).resolves.toBeNull();
    });
  });
});
