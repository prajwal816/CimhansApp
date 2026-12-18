import 'reflect-metadata';
import { readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { NestFactory } from '@nestjs/core';
import { type NestExpressApplication } from '@nestjs/platform-express';
import { AppModule } from '../app.module';
import { API_PREFIX } from '../configure-app';
import { loadConfig } from '../core/config/env';
import { buildOpenApiDocument } from '../openapi';

/** The committed contract the Flutter client is generated from. */
const CONTRACT_PATH = path.resolve(__dirname, '..', '..', '..', 'contracts', 'openapi.json');

/**
 * Writes contracts/openapi.json, or with --check fails when the committed file is out of date
 * (run in CI). No database is used: a PostgreSQL pool connects only on its first query, and
 * building the document runs none, so no network or credentials are needed.
 */
async function main(): Promise<void> {
  const check = process.argv.includes('--check');
  const config = loadConfig({ APP_ENV: 'test', DATABASE_URL: 'postgres://openapi-export.invalid/unused' });
  const app = await NestFactory.create<NestExpressApplication>(AppModule.forRoot(config), {
    bodyParser: false,
    logger: false,
  });
  app.setGlobalPrefix(API_PREFIX);
  const document = buildOpenApiDocument(app);
  await app.close();

  const generated = `${JSON.stringify(document, null, 2)}\n`;
  if (check) {
    const committed = await readFile(CONTRACT_PATH, 'utf8').catch(() => '');
    if (committed.replace(/\r\n/g, '\n') !== generated) {
      console.error(
        'contracts/openapi.json is out of date. Run: npm run openapi:export (in backend/) and commit it.',
      );
      process.exitCode = 1;
      return;
    }
    console.log('contracts/openapi.json is up to date.');
    return;
  }
  await writeFile(CONTRACT_PATH, generated, 'utf8');
  console.log(`Wrote ${path.relative(process.cwd(), CONTRACT_PATH)}`);
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : String(error));
  process.exitCode = 1;
});
