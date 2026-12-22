import { type Server } from 'node:http';
import { Body, Controller, Get, type INestApplication, Post } from '@nestjs/common';
import { PATH_METADATA } from '@nestjs/common/constants';
import { ModulesContainer } from '@nestjs/core';
import { type NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { IsInt, IsString, Length, Max, Min } from 'class-validator';
import request from 'supertest';
import { AppModule } from '../../src/app.module';
import { configureApp } from '../../src/configure-app';
import {
  ACCESS_POLICY,
  AuthenticatedOnly,
  Public,
  RequirePermissions,
} from '../../src/core/auth/access.decorators';
import { type AuthenticatedUser, type RequestContext } from '../../src/core/auth/authenticated-user';
import { type Authentication, AUTHENTICATOR, type Authenticator } from '../../src/core/auth/authenticator';
import { type PermissionKey } from '../../src/core/auth/permissions';
import { loadConfig } from '../../src/core/config/env';
import { type Database } from '../../src/core/database/database';
import { DATABASE } from '../../src/core/database/database.module';

class EchoDto {
  @IsString()
  @Length(1, 40)
  readonly name!: string;

  @IsInt()
  @Min(0)
  @Max(120)
  readonly age!: number;
}

/** Routes that exist only in this test, to exercise the global guard, pipe and error filter. */
@Controller('probe')
class ProbeController {
  @Get('no-policy')
  noPolicy() {
    return { reached: true };
  }

  @AuthenticatedOnly()
  @Get('signed-in')
  signedIn() {
    return { reached: true };
  }

  @RequirePermissions('audit.view')
  @Get('audit')
  audit() {
    return { reached: true };
  }

  @Public()
  @Post('echo')
  echo(@Body() body: EchoDto) {
    return body;
  }

  @Public()
  @Get('database-rule')
  databaseRule() {
    // What the pg driver throws when a rule trigger refuses a write (relationship rule).
    throw Object.assign(new Error('guardian may not message about patient 0000-secret'), {
      severity: 'ERROR',
      code: 'CH006',
    });
  }

  @Public()
  @Get('crash')
  crash() {
    throw new Error('connection to db.internal:5432 failed for parent.one@example.com');
  }
}

/** A controller-level policy is replaced by a method-level one. */
@Public()
@Controller('probe-override')
class OverrideProbeController {
  @Get('open')
  open() {
    return { reached: true };
  }

  @RequirePermissions('audit.view')
  @Get('restricted')
  restricted() {
    return { reached: true };
  }
}

/** Test-only: the signed-in user's permissions come from a header. Never used outside tests. */
class HeaderAuthenticator implements Authenticator {
  authenticate(req: RequestContext): Promise<Authentication> {
    const header = req.header('x-test-permissions');
    if (header === undefined) {
      return Promise.resolve({ kind: 'anonymous' });
    }
    const authenticatedAt = new Date();
    const user: AuthenticatedUser = {
      id: '00000000-0001-4000-8000-000000000001',
      accountType: 'admin',
      roles: [],
      permissions: new Set(header.split(',').filter(Boolean) as PermissionKey[]),
      authenticatedAt,
      secondFactor: true,
      hasPendingConsents: false,
    };
    return Promise.resolve({
      kind: 'signed_in',
      identity: {
        subject: 'header-test-user',
        email: null,
        emailVerified: true,
        authTime: authenticatedAt,
        secondFactor: 'totp',
      },
      user,
    });
  }
}

const unavailableDatabase: Database = {
  driver: 'pglite',
  query: () => Promise.reject(new Error('database unavailable')),
  exec: () => Promise.reject(new Error('database unavailable')),
  transaction: () => Promise.reject(new Error('database unavailable')),
  close: () => Promise.resolve(),
};

async function createApp(
  env: Record<string, string>,
  overrides: { authenticator?: Authenticator; database?: Database } = {},
): Promise<INestApplication> {
  const config = loadConfig({ APP_ENV: 'test', DATABASE_URL: 'pglite:memory', ...env });
  let builder = Test.createTestingModule({
    imports: [AppModule.forRoot(config)],
    controllers: [ProbeController, OverrideProbeController],
  });
  if (overrides.authenticator) {
    builder = builder.overrideProvider(AUTHENTICATOR).useValue(overrides.authenticator);
  }
  if (overrides.database) {
    builder = builder.overrideProvider(DATABASE).useValue(overrides.database);
  }
  const moduleRef = await builder.compile();
  const app = moduleRef.createNestApplication<NestExpressApplication>({ bodyParser: false, logger: false });
  configureApp(app, config);
  await app.init();
  return app;
}

const server = (app: INestApplication) => app.getHttpServer() as Server;

function expectProblem(response: request.Response, status: number, code: string): void {
  expect(response.status).toBe(status);
  expect(response.headers['content-type']).toMatch(/^application\/problem\+json/);
  expect(response.body).toMatchObject({ type: `urn:cimhans-care:problem:${code}`, status, code });
  expect(typeof response.body.title).toBe('string');
}

describe('HTTP API (end to end)', () => {
  describe('with the real wiring (no identity provider until milestone 02)', () => {
    let app: INestApplication;

    beforeAll(async () => {
      app = await createApp({});
    });
    afterAll(() => app?.close());

    it('answers the health probes without sign-in', async () => {
      const live = await request(server(app)).get('/api/v1/health/live');
      expect(live.status).toBe(200);
      expect(live.body).toEqual({ status: 'ok' });

      const ready = await request(server(app)).get('/api/v1/health/ready');
      expect(ready.status).toBe(200);
      expect(ready.body).toEqual({ status: 'ok' });
    });

    it('sends security headers and forbids caching on every response', async () => {
      for (const path of ['/api/v1/health/live', '/api/v1/probe/signed-in', '/api/v1/does-not-exist']) {
        const response = await request(server(app)).get(path);
        expect(response.headers['cache-control']).toBe('no-store');
        expect(response.headers['x-content-type-options']).toBe('nosniff');
        expect(response.headers['strict-transport-security']).toBeDefined();
        expect(response.headers['x-powered-by']).toBeUndefined();
      }
    });

    it('returns a well-formed caller request id, or replaces it', async () => {
      const kept = await request(server(app))
        .get('/api/v1/health/live')
        .set('X-Request-Id', 'client-request-0001');
      expect(kept.headers['x-request-id']).toBe('client-request-0001');

      const replaced = await request(server(app))
        .get('/api/v1/health/live')
        .set('X-Request-Id', 'not valid; <script>');
      expect(replaced.headers['x-request-id']).toMatch(/^[0-9a-f-]{36}$/);
    });

    it('refuses a route that declares no access policy (deny by default)', async () => {
      const response = await request(server(app)).get('/api/v1/probe/no-policy');
      expectProblem(response, 403, 'forbidden');
      expect(response.body).not.toHaveProperty('reached');
    });

    it('answers 401 with a Bearer challenge for every route that needs sign-in', async () => {
      for (const path of [
        '/api/v1/probe/signed-in',
        '/api/v1/probe/audit',
        '/api/v1/probe-override/restricted',
      ]) {
        const response = await request(server(app)).get(path).set('Authorization', 'Bearer forged-token');
        expectProblem(response, 401, 'authentication_required');
        expect(response.headers['www-authenticate']).toBe('Bearer');
        expect(response.body.requestId).toBe(response.headers['x-request-id']);
      }
      const open = await request(server(app)).get('/api/v1/probe-override/open');
      expect(open.status).toBe(200);
    });

    it('answers unknown routes with 404 problem details', async () => {
      const response = await request(server(app)).get('/api/v1/does-not-exist?patient=Sample');
      expectProblem(response, 404, 'not_found');
      expect(response.body.instance).toBe('/api/v1/does-not-exist');
    });

    it('validates bodies: 422 with field errors, unknown fields refused, values never echoed', async () => {
      const valid = await request(server(app)).post('/api/v1/probe/echo').send({ name: 'Sample', age: 7 });
      expect(valid.status).toBe(201);
      expect(valid.body).toEqual({ name: 'Sample', age: 7 });

      const invalid = await request(server(app))
        .post('/api/v1/probe/echo')
        .send({ name: '', age: 'seven', diagnosis: 'should not be accepted' });
      expectProblem(invalid, 422, 'validation_failed');
      const fields = (invalid.body.errors as { field: string }[]).map((error) => error.field);
      expect(new Set(fields)).toEqual(new Set(['name', 'age', 'diagnosis']));
      expect(JSON.stringify(invalid.body)).not.toContain('should not be accepted');
    });

    it('answers malformed and oversized JSON with problem details', async () => {
      const malformed = await request(server(app))
        .post('/api/v1/probe/echo')
        .set('Content-Type', 'application/json')
        .send('{"name": ');
      expectProblem(malformed, 400, 'bad_request');

      const oversized = await request(server(app))
        .post('/api/v1/probe/echo')
        .set('Content-Type', 'application/json')
        .send(JSON.stringify({ name: 'x'.repeat(1_100_000), age: 1 }));
      expectProblem(oversized, 413, 'payload_too_large');
    });

    it('maps database rule errors without revealing database details', async () => {
      const response = await request(server(app)).get('/api/v1/probe/database-rule');
      expectProblem(response, 404, 'not_found');
      expect(JSON.stringify(response.body)).not.toMatch(/guardian|secret|CH006/);
    });

    it('hides the cause of unexpected errors from the caller', async () => {
      const response = await request(server(app)).get('/api/v1/probe/crash');
      expectProblem(response, 500, 'internal_error');
      expect(JSON.stringify(response.body)).not.toMatch(/db\.internal|example\.com|5432/);
    });

    it('sends no CORS headers unless origins are configured', async () => {
      const response = await request(server(app))
        .get('/api/v1/health/live')
        .set('Origin', 'https://unknown.example.org');
      expect(response.headers['access-control-allow-origin']).toBeUndefined();
    });

    it('declares an access policy on every route (the probe without one is deliberate)', () => {
      const missing: string[] = [];
      for (const module of app.get(ModulesContainer).values()) {
        for (const wrapper of module.controllers.values()) {
          const controller = wrapper.metatype as (abstract new (...args: never[]) => object) | null;
          if (!controller) {
            continue;
          }
          const prototype = controller.prototype as Record<string, unknown>;
          for (const name of Object.getOwnPropertyNames(prototype)) {
            const handler = prototype[name];
            if (
              name === 'constructor' ||
              typeof handler !== 'function' ||
              !Reflect.hasMetadata(PATH_METADATA, handler)
            ) {
              continue;
            }
            const policy: unknown =
              Reflect.getMetadata(ACCESS_POLICY, handler) ?? Reflect.getMetadata(ACCESS_POLICY, controller);
            if (!policy) {
              missing.push(`${controller.name}.${name}`);
            }
          }
        }
      }
      expect(missing).toEqual(['ProbeController.noPolicy']);
    });
  });

  describe('with a signed-in user, configured origins and an unavailable database', () => {
    let app: INestApplication;

    beforeAll(async () => {
      app = await createApp(
        { CORS_ORIGINS: 'https://app.example.org' },
        { authenticator: new HeaderAuthenticator(), database: unavailableDatabase },
      );
    });
    afterAll(() => app?.close());

    it('lets a signed-in user through only with every permission the route requires', async () => {
      const without = await request(server(app))
        .get('/api/v1/probe/audit')
        .set('x-test-permissions', 'roles.view,analytics.view');
      expectProblem(without, 403, 'forbidden');

      const withPermission = await request(server(app))
        .get('/api/v1/probe/audit')
        .set('x-test-permissions', 'audit.view');
      expect(withPermission.status).toBe(200);

      const signedIn = await request(server(app))
        .get('/api/v1/probe/signed-in')
        .set('x-test-permissions', '');
      expect(signedIn.status).toBe(200);

      // Signing in never unlocks a route without a policy.
      const noPolicy = await request(server(app))
        .get('/api/v1/probe/no-policy')
        .set('x-test-permissions', 'audit.view');
      expectProblem(noPolicy, 403, 'forbidden');
    });

    it('allows only the configured browser origins', async () => {
      const preflight = (origin: string) =>
        request(server(app))
          .options('/api/v1/health/live')
          .set('Origin', origin)
          .set('Access-Control-Request-Method', 'GET');

      const allowed = await preflight('https://app.example.org');
      expect(allowed.status).toBe(204);
      expect(allowed.headers['access-control-allow-origin']).toBe('https://app.example.org');

      const refused = await preflight('https://unknown.example.org');
      expect(refused.headers['access-control-allow-origin']).toBeUndefined();
    });

    it('reports not ready when the database cannot be reached, but stays live', async () => {
      const ready = await request(server(app)).get('/api/v1/health/ready');
      expectProblem(ready, 503, 'service_unavailable');
      expect(JSON.stringify(ready.body)).not.toContain('database unavailable');

      const live = await request(server(app)).get('/api/v1/health/live');
      expect(live.status).toBe(200);
    });
  });
});
