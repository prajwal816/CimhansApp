import { loadConfig } from '../core/config/env';
import { openDatabase } from '../core/database/database';
import { migrate } from '../core/database/database-setup';

/** Applies pending migrations from database/migrations. Usage: npm run db:migrate */
async function main(): Promise<void> {
  const config = loadConfig(process.env);
  const db = await openDatabase(config.DATABASE_URL, { poolMax: 1, applicationName: 'cimhans-care-migrate' });
  try {
    const result = await migrate(db, config.DATABASE_SQL_DIR, (message) => console.log(message));
    console.log(
      `Migrations: ${result.applied.length} applied, ${result.alreadyApplied.length} already up to date.`,
    );
  } finally {
    await db.close();
  }
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : String(error));
  process.exitCode = 1;
});
