import { mkdir } from 'node:fs/promises';
import { PGlite, type Transaction } from '@electric-sql/pglite';
import { btree_gist } from '@electric-sql/pglite/contrib/btree_gist';
import { Logger } from '@nestjs/common';
import { Pool, type PoolClient, types } from 'pg';

/** Dependency-injection token of the application Database (DatabaseModule). */
export const DATABASE = Symbol('DATABASE');

export interface QueryResult<Row> {
  rows: Row[];
  affectedRows: number;
}

/** Runs SQL on the pool or inside one transaction. */
export interface SqlExecutor {
  query<Row = Record<string, unknown>>(text: string, params?: readonly unknown[]): Promise<QueryResult<Row>>;
  /** Runs a script of one or more statements. Scripts take no parameters. */
  exec(script: string): Promise<void>;
}

/** The application database: a PostgreSQL pool, or PGlite (PostgreSQL in WebAssembly) for local work and tests. */
export interface Database extends SqlExecutor {
  readonly driver: 'postgres' | 'pglite';
  /** Runs fn in a transaction: committed when fn resolves, rolled back when it throws. */
  transaction<T>(fn: (tx: SqlExecutor) => Promise<T>): Promise<T>;
  close(): Promise<void>;
}

export interface OpenDatabaseOptions {
  poolMax?: number;
  applicationName?: string;
}

const POSTGRES_URL = /^postgres(ql)?:\/\//;
const PGLITE_PREFIX = 'pglite:';

const asText = (value: string) => value;

/**
 * Result parsing that differs between the drivers, made identical (schema-types.ts relies on it):
 * bigint as a number (counts and identity ids stay far below 2^53), date and interval as text.
 * Calendar dates must never become a Date, which would shift them by the server's time zone.
 */
const PARSERS: Readonly<Record<number, (value: string) => unknown>> = {
  20: (value) => Number(value), // int8
  1082: asText, // date
  1186: asText, // interval
};

type TextParser = (value: string) => unknown;

const pgTypes = {
  getTypeParser: ((oid: number, format?: 'text' | 'binary'): TextParser => {
    const custom = format === 'binary' ? undefined : PARSERS[oid];
    return custom ?? (types.getTypeParser(oid, format) as TextParser);
  }) as typeof types.getTypeParser,
};

/**
 * Opens the database named by url:
 *   postgres://… or postgresql://…   PostgreSQL connection pool
 *   pglite:memory                     in-memory PGlite (tests)
 *   pglite:<directory>                PGlite stored in a local directory (local development only)
 */
export async function openDatabase(url: string, options: OpenDatabaseOptions = {}): Promise<Database> {
  if (url.startsWith(PGLITE_PREFIX)) {
    const location = url.slice(PGLITE_PREFIX.length);
    const inMemory = location === '' || location === 'memory';
    if (!inMemory) {
      // PGlite creates only the last folder of the path; create the parents on first use.
      await mkdir(location, { recursive: true });
    }
    const pglite = inMemory
      ? new PGlite({ extensions: { btree_gist }, parsers: PARSERS })
      : new PGlite(location, { extensions: { btree_gist }, parsers: PARSERS });
    await pglite.waitReady;
    await pglite.exec("set time zone 'UTC'");
    return new PgliteDatabase(pglite);
  }
  if (POSTGRES_URL.test(url)) {
    const pool = new Pool({
      connectionString: url,
      max: options.poolMax ?? 10,
      application_name: options.applicationName ?? 'cimhans-care-api',
      options: '-c TimeZone=UTC',
      types: pgTypes,
    });
    // An idle client can lose its connection; without a listener the process would crash.
    pool.on('error', (error) => new Logger('Database').error(`Idle database client error: ${error.message}`));
    return new PostgresDatabase(pool);
  }
  throw new Error('DATABASE_URL must start with postgres://, postgresql:// or pglite:');
}

/** The SQLSTATE of a database error (e.g. 23505, CH004), or undefined for other errors. */
export function sqlStateOf(error: unknown): string | undefined {
  if (typeof error !== 'object' || error === null || !('severity' in error) || !('code' in error)) {
    return undefined;
  }
  const code = (error as { code: unknown }).code;
  return typeof code === 'string' && /^[0-9A-Z]{5}$/.test(code) ? code : undefined;
}

class PostgresDatabase implements Database {
  readonly driver = 'postgres' as const;

  constructor(private readonly pool: Pool) {}

  async query<Row>(text: string, params: readonly unknown[] = []): Promise<QueryResult<Row>> {
    const result = await this.pool.query(text, [...params]);
    return { rows: result.rows as Row[], affectedRows: result.rowCount ?? 0 };
  }

  async exec(script: string): Promise<void> {
    await this.pool.query(script);
  }

  async transaction<T>(fn: (tx: SqlExecutor) => Promise<T>): Promise<T> {
    const client = await this.pool.connect();
    try {
      await client.query('begin');
      const result = await fn(new PostgresClientExecutor(client));
      await client.query('commit');
      return result;
    } catch (error) {
      await client.query('rollback').catch(() => undefined);
      throw error;
    } finally {
      client.release();
    }
  }

  async close(): Promise<void> {
    await this.pool.end();
  }
}

class PostgresClientExecutor implements SqlExecutor {
  constructor(private readonly client: PoolClient) {}

  async query<Row>(text: string, params: readonly unknown[] = []): Promise<QueryResult<Row>> {
    const result = await this.client.query(text, [...params]);
    return { rows: result.rows as Row[], affectedRows: result.rowCount ?? 0 };
  }

  async exec(script: string): Promise<void> {
    await this.client.query(script);
  }
}

class PgliteDatabase implements Database {
  readonly driver = 'pglite' as const;

  constructor(private readonly pglite: PGlite) {}

  async query<Row>(text: string, params: readonly unknown[] = []): Promise<QueryResult<Row>> {
    const result = await this.pglite.query<Row>(text, [...params]);
    return { rows: result.rows, affectedRows: result.affectedRows ?? 0 };
  }

  async exec(script: string): Promise<void> {
    await this.pglite.exec(script);
  }

  transaction<T>(fn: (tx: SqlExecutor) => Promise<T>): Promise<T> {
    return this.pglite.transaction((tx) => fn(new PgliteTransactionExecutor(tx)));
  }

  async close(): Promise<void> {
    if (!this.pglite.closed) {
      await this.pglite.close();
    }
  }
}

class PgliteTransactionExecutor implements SqlExecutor {
  constructor(private readonly tx: Transaction) {}

  async query<Row>(text: string, params: readonly unknown[] = []): Promise<QueryResult<Row>> {
    const result = await this.tx.query<Row>(text, [...params]);
    return { rows: result.rows, affectedRows: result.affectedRows ?? 0 };
  }

  async exec(script: string): Promise<void> {
    await this.tx.exec(script);
  }
}
