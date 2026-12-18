import { loadConfig } from '../core/config/env';
import { openDatabase } from '../core/database/database';
import { seedDevelopmentData, seedReference } from '../core/database/database-setup';

/**
 * Usage:
 *   npm run db:seed:reference   clinic reference data (every environment)
 *   npm run db:seed:dev         reference data + synthetic demonstration data (never production)
 */
async function main(): Promise<void> {
  const target = process.argv[2];
  if (target !== 'reference' && target !== 'dev') {
    throw new Error('Usage: db-seed.js reference|dev');
  }
  const config = loadConfig(process.env);
  const db = await openDatabase(config.DATABASE_URL, { poolMax: 1, applicationName: 'cimhans-care-seed' });
  const log = (message: string) => console.log(message);
  try {
    const reference = await seedReference(db, config.DATABASE_SQL_DIR, log);
    console.log(
      `Reference seeds: ${reference.applied.length} applied, ${reference.alreadyApplied.length} already applied.`,
    );
    if (target === 'dev') {
      const dev = await seedDevelopmentData(db, config.APP_ENV, config.DATABASE_SQL_DIR, log);
      console.log(
        `Synthetic seeds: ${dev.applied.length} applied, ${dev.alreadyApplied.length} already applied.`,
      );
    }
  } finally {
    await db.close();
  }
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : String(error));
  process.exitCode = 1;
});
