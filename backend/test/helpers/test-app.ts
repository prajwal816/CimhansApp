import { type Server } from 'node:http';
import { type INestApplication, type Type } from '@nestjs/common';
import { type NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { AppModule } from '../../src/app.module';
import { configureApp } from '../../src/configure-app';
import { IDENTITY_PROVIDER, type IdentityProvider } from '../../src/core/auth/identity';
import { loadConfig } from '../../src/core/config/env';
import { DATABASE, type Database } from '../../src/core/database/database';
import { FakeIdentityProvider } from './fake-identity-provider';

export interface TestApp<Identities extends IdentityProvider = FakeIdentityProvider> {
  app: INestApplication;
  server: Server;
  identities: Identities;
  close(): Promise<void>;
}

interface TestAppOptions {
  controllers?: Type[];
  env?: Record<string, string>;
}

/**
 * The real application (guards, pipes, filters, modules) on a test database, with the fake
 * identity provider. The test owns the database: closing the app leaves it open.
 */
export function createTestApp(db: Database, options: TestAppOptions = {}): Promise<TestApp> {
  return buildTestApp(db, options, new FakeIdentityProvider());
}

/**
 * The same application with its real FirebaseIdentityProvider, talking to the Firebase Auth
 * emulator named by FIREBASE_AUTH_EMULATOR_HOST (test/emulator; see auth-emulator.ts).
 */
export function createEmulatorTestApp(
  db: Database,
  options: TestAppOptions = {},
): Promise<TestApp<IdentityProvider>> {
  const host = process.env.FIREBASE_AUTH_EMULATOR_HOST;
  if (!host) {
    throw new Error('FIREBASE_AUTH_EMULATOR_HOST is not set: start the Auth emulator first.');
  }
  return buildTestApp<IdentityProvider>(
    db,
    {
      ...options,
      env: { FIREBASE_PROJECT_ID: 'demo-cimhans-care', FIREBASE_AUTH_EMULATOR_HOST: host, ...options.env },
    },
    null,
  );
}

async function buildTestApp<Identities extends IdentityProvider>(
  db: Database,
  options: TestAppOptions,
  fake: Identities | null,
): Promise<TestApp<Identities>> {
  const config = loadConfig({
    APP_ENV: 'test',
    DATABASE_URL: 'pglite:memory',
    // Tests make many requests from one address; rate-limit.spec.ts sets low limits itself.
    RATE_LIMIT_PER_IP: '100000',
    RATE_LIMIT_AUTH_PER_IP: '10000',
    RATE_LIMIT_PER_USER: '100000',
    ...options.env,
  });
  const shared: Database = {
    driver: db.driver,
    query: (text, params) => db.query(text, params),
    exec: (script) => db.exec(script),
    transaction: (work) => db.transaction(work),
    close: () => Promise.resolve(),
  };
  let builder = Test.createTestingModule({
    imports: [AppModule.forRoot(config)],
    controllers: options.controllers ?? [],
  })
    .overrideProvider(DATABASE)
    .useValue(shared);
  if (fake) {
    builder = builder.overrideProvider(IDENTITY_PROVIDER).useValue(fake);
  }
  const moduleRef = await builder.compile();
  const app = moduleRef.createNestApplication<NestExpressApplication>({ bodyParser: false, logger: false });
  configureApp(app, config);
  await app.init();
  return {
    app,
    server: app.getHttpServer(),
    identities: fake ?? app.get<Identities>(IDENTITY_PROVIDER),
    close: () => app.close(),
  };
}
