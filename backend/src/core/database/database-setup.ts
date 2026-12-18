import { type AppEnvironment } from '../config/env';
import { type Database } from './database';
import { runSqlDirectory, type RunSqlDirectoryResult } from './sql-file-runner';
import { sqlDirectories } from './sql-paths';

/** Environments in which the synthetic demonstration seed may run. Never production. */
export const DEV_SEED_ENVIRONMENTS: readonly AppEnvironment[] = ['local', 'test', 'staging'];

export function migrate(db: Database, sqlRoot?: string, log?: (message: string) => void) {
  return runSqlDirectory(db, {
    directory: sqlDirectories(sqlRoot).migrations,
    historyTable: 'schema_migrations',
    log,
  });
}

export function seedReference(db: Database, sqlRoot?: string, log?: (message: string) => void) {
  return runSqlDirectory(db, {
    directory: sqlDirectories(sqlRoot).referenceSeeds,
    historyTable: 'schema_seeds',
    namespace: 'reference/',
    log,
  });
}

/**
 * Loads synthetic demonstration data. Refused in production here and again inside the SQL file,
 * which checks the app.environment setting this function passes in.
 */
export async function seedDevelopmentData(
  db: Database,
  environment: AppEnvironment,
  sqlRoot?: string,
  log?: (message: string) => void,
): Promise<RunSqlDirectoryResult> {
  if (!DEV_SEED_ENVIRONMENTS.includes(environment)) {
    throw new Error(`Synthetic demonstration data is never loaded in the ${environment} environment.`);
  }
  return runSqlDirectory(db, {
    directory: sqlDirectories(sqlRoot).devSeeds,
    historyTable: 'schema_seeds',
    namespace: 'dev/',
    // environment is one of a fixed set of words, so inlining it is safe.
    preamble: `select set_config('app.environment', '${environment}', true);`,
    log,
  });
}
