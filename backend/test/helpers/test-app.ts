import { type Server } from 'node:http';
import { type INestApplication, type Type } from '@nestjs/common';
import { type NestExpressApplication } from '@nestjs/platform-express';
import { Test } from '@nestjs/testing';
import { AppModule } from '../../src/app.module';
import { configureApp } from '../../src/configure-app';
import { IDENTITY_PROVIDER } from '../../src/core/auth/identity';
import { loadConfig } from '../../src/core/config/env';
import { DATABASE, type Database } from '../../src/core/database/database';
import { FakeIdentityProvider } from './fake-identity-provider';

export interface TestApp {
  app: INestApplication;
  server: Server;
  identities: FakeIdentityProvider;
  close(): Promise<void>;
}

/**
 * The real application (guards, pipes, filters, modules) on a test database, with the fake
 * identity provider. The test owns the database: closing the app leaves it open.
 */
export async function createTestApp(
  db: Database,
  options: { controllers?: Type[]; env?: Record<string, string> } = {},
): Promise<TestApp> {
  const config = loadConfig({
    APP_ENV: 'test',
    DATABASE_URL: 'pglite:memory',
    // Tests make many requests from one address; rate-limit.spec.ts sets low limits itself.
    RATE_LIMIT_PER_IP: '100000',
    RATE_LIMIT_AUTH_PER_IP: '10000',
    RATE_LIMIT_PER_USER: '100000',
    ...options.env,
  });
  const identities = new FakeIdentityProvider();
  const shared: Database = {
    driver: db.driver,
    query: (text, params) => db.query(text, params),
    exec: (script) => db.exec(script),
    transaction: (work) => db.transaction(work),
    close: () => Promise.resolve(),
  };
  const moduleRef = await Test.createTestingModule({
    imports: [AppModule.forRoot(config)],
    controllers: options.controllers ?? [],
  })
    .overrideProvider(DATABASE)
    .useValue(shared)
    .overrideProvider(IDENTITY_PROVIDER)
    .useValue(identities)
    .compile();
  const app = moduleRef.createNestApplication<NestExpressApplication>({ bodyParser: false, logger: false });
  configureApp(app, config);
  await app.init();
  return { app, server: app.getHttpServer(), identities, close: () => app.close() };
}
