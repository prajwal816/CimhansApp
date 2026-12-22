import { randomUUID } from 'node:crypto';
import { Client } from 'pg';
import { type Database, type SqlExecutor, openDatabase, sqlStateOf } from '../../src/core/database/database';
import { migrate, seedDevelopmentData, seedReference } from '../../src/core/database/database-setup';

export interface TestDatabase {
  db: Database;
  /** The new database's URL on the server (TEST_DATABASE_URL set); undefined on PGlite. */
  url?: string;
  close(): Promise<void>;
}

export interface TestDatabaseOptions {
  /** Apply all migrations (default true). */
  migrate?: boolean;
  /** Seeds to load after migrating, in order. */
  seeds?: ReadonlyArray<'reference' | 'dev'>;
}

/**
 * A fresh, empty database for one test file:
 *   - default: in-process PGlite (PostgreSQL compiled to WebAssembly), nothing to install;
 *   - TEST_DATABASE_URL set (CI): a new database on that PostgreSQL server, dropped afterwards.
 */
export async function createTestDatabase(options: TestDatabaseOptions = {}): Promise<TestDatabase> {
  const serverUrl = process.env.TEST_DATABASE_URL;
  let db: Database;
  let databaseUrl: string | undefined;
  let dropDatabase: () => Promise<void> = () => Promise.resolve();

  if (serverUrl) {
    const name = `cimhans_test_${randomUUID().replaceAll('-', '')}`;
    const admin = new Client({ connectionString: serverUrl });
    await admin.connect();
    await admin.query(`create database ${name}`);
    await admin.end();
    const url = new URL(serverUrl);
    url.pathname = `/${name}`;
    databaseUrl = url.toString();
    db = await openDatabase(databaseUrl, { poolMax: 4, applicationName: 'cimhans-care-tests' });
    dropDatabase = async () => {
      const cleanup = new Client({ connectionString: serverUrl });
      await cleanup.connect();
      await cleanup.query(`drop database if exists ${name} with (force)`);
      await cleanup.end();
    };
  } else {
    db = await openDatabase('pglite:memory');
  }

  if (options.migrate ?? true) {
    await migrate(db);
  }
  for (const seed of options.seeds ?? []) {
    if (seed === 'reference') {
      await seedReference(db);
    } else {
      await seedDevelopmentData(db, 'test');
    }
  }

  return {
    db,
    url: databaseUrl,
    close: async () => {
      await db.close();
      await dropDatabase();
    },
  };
}

class Rollback extends Error {}

/** Runs fn in a transaction that is always rolled back, so tests in a file do not affect each other. */
export async function inRollback(db: Database, fn: (tx: SqlExecutor) => Promise<void>): Promise<void> {
  try {
    await db.transaction(async (tx) => {
      await fn(tx);
      throw new Rollback();
    });
  } catch (error) {
    if (!(error instanceof Rollback)) {
      throw error;
    }
  }
}

/**
 * Asserts that a statement fails with the given SQLSTATE (e.g. 'CH004', '23P01'). Uses a savepoint,
 * so the surrounding transaction stays usable.
 */
export async function expectSqlState(
  tx: SqlExecutor,
  sqlState: string,
  text: string,
  params: readonly unknown[] = [],
): Promise<void> {
  await tx.exec('savepoint expect_sql_state');
  let failure: unknown;
  try {
    await tx.query(text, params);
  } catch (error) {
    failure = error;
  }
  if (failure === undefined) {
    await tx.exec('release savepoint expect_sql_state');
    throw new Error(`Expected SQLSTATE ${sqlState}, but the statement succeeded:\n${text}`);
  }
  await tx.exec('rollback to savepoint expect_sql_state');
  const actual = sqlStateOf(failure);
  if (actual !== sqlState) {
    const message = failure instanceof Error ? failure.message : JSON.stringify(failure);
    throw new Error(`Expected SQLSTATE ${sqlState}, got ${actual ?? 'no SQLSTATE'}: ${message}`);
  }
}

/** Sets the acting user for triggers that record who made a change (local to the transaction). */
export async function actAs(tx: SqlExecutor, userId: string, reason?: string): Promise<void> {
  await tx.query("select set_config('app.actor_user_id', $1, true)", [userId]);
  if (reason) {
    await tx.query("select set_config('app.change_reason', $1, true)", [reason]);
  }
}
