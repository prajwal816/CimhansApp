import {
  type Compilable,
  DummyDriver,
  Kysely,
  PostgresAdapter,
  PostgresIntrospector,
  PostgresQueryCompiler,
} from 'kysely';
import { type SqlExecutor } from './database';
import { type DB } from './schema.generated';

/**
 * The Kysely query builder (ADR-003), used to build SQL only. Queries run through SqlExecutor,
 * so PostgreSQL and PGlite share one transaction implementation (database.ts). Values always
 * travel as parameters; never put them into sql`` fragments with sql.raw or sql.lit.
 */
export const qb = new Kysely<DB>({
  dialect: {
    createAdapter: () => new PostgresAdapter(),
    createDriver: () => new DummyDriver(),
    createIntrospector: (db) => new PostgresIntrospector(db),
    createQueryCompiler: () => new PostgresQueryCompiler(),
  },
});

/** Runs a query and returns its rows. */
export async function all<Row>(executor: SqlExecutor, query: Compilable<Row>): Promise<Row[]> {
  const { sql, parameters } = query.compile();
  return (await executor.query<Row>(sql, parameters)).rows;
}

/** Runs a query and returns its first row, if any. */
export async function first<Row>(executor: SqlExecutor, query: Compilable<Row>): Promise<Row | undefined> {
  return (await all(executor, query))[0];
}

/** Runs a statement and returns the number of rows it changed. */
export async function execute(executor: SqlExecutor, query: Compilable<unknown>): Promise<number> {
  const { sql, parameters } = query.compile();
  return (await executor.query(sql, parameters)).affectedRows;
}
