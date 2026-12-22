import { readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { format, resolveConfig } from 'prettier';
import { openDatabase } from '../core/database/database';
import { migrate } from '../core/database/database-setup';
import { generateSchemaTypes, SCHEMA_TYPES_FILE } from '../core/database/schema-types';

const BACKEND_ROOT = path.resolve(__dirname, '..', '..');

/**
 * Writes src/core/database/schema.generated.ts from the migrations (applied to a fresh in-memory
 * PGlite database), or with --check fails when the committed file is out of date.
 */
async function main(): Promise<void> {
  const check = process.argv.includes('--check');
  const target = path.join(BACKEND_ROOT, SCHEMA_TYPES_FILE);
  const db = await openDatabase('pglite:memory');
  let generated: string;
  try {
    await migrate(db);
    const source = await generateSchemaTypes(db);
    generated = await format(source, { ...(await resolveConfig(target)), filepath: target });
  } finally {
    await db.close();
  }

  if (check) {
    const committed = await readFile(target, 'utf8').catch(() => '');
    if (committed.replace(/\r\n/g, '\n') !== generated) {
      console.error(
        `${SCHEMA_TYPES_FILE} is out of date. Run: npm run db:types (in backend/) and commit it.`,
      );
      process.exitCode = 1;
      return;
    }
    console.log(`${SCHEMA_TYPES_FILE} is up to date.`);
    return;
  }
  await writeFile(target, generated, 'utf8');
  console.log(`Wrote ${SCHEMA_TYPES_FILE}`);
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : String(error));
  process.exitCode = 1;
});
