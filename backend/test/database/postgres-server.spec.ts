import { Test } from '@nestjs/testing';
import { ConfigModule } from '../../src/core/config/config.module';
import { loadConfig } from '../../src/core/config/env';
import { DATABASE, type Database, type SqlExecutor, openDatabase } from '../../src/core/database/database';
import { DatabaseModule } from '../../src/core/database/database.module';
import { migrate } from '../../src/core/database/database-setup';
import { readSqlFiles } from '../../src/core/database/sql-file-runner';
import { sqlDirectories } from '../../src/core/database/sql-paths';
import { runUnitOfWork } from '../../src/core/database/unit-of-work';
import { users } from '../helpers/fixtures';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

interface Session {
  pid: number;
  actor: string | null;
}

async function sessionOf(executor: SqlExecutor): Promise<Session> {
  const { rows } = await executor.query<Session>(
    'select pg_backend_pid() as pid, current_actor_id() as actor',
  );
  const [row] = rows;
  if (!row) {
    throw new Error('The session query returned no row.');
  }
  return row;
}

function deferred(): { promise: Promise<void>; resolve: () => void } {
  let resolve: () => void = () => undefined;
  const promise = new Promise<void>((done) => {
    resolve = done;
  });
  return { promise, resolve };
}

/**
 * Behaviour that needs a real PostgreSQL server, where the API holds several connections at once.
 * PGlite has a single connection, so these tests run only when TEST_DATABASE_URL names a server:
 * the CI job backend-postgres, or locally infrastructure/local/compose.yaml.
 */
describe.skipIf(!process.env.TEST_DATABASE_URL)('On a PostgreSQL server', () => {
  let t: TestDatabase;
  let url: string;

  beforeAll(async () => {
    t = await createTestDatabase();
    if (!t.url) {
      throw new Error('createTestDatabase did not create a database on the server.');
    }
    url = t.url;
  });
  afterAll(() => t?.close());

  const openPool = (poolMax: number) => openDatabase(url, { poolMax, applicationName: 'cimhans-care-tests' });

  it('runs PostgreSQL 17, the version production will use', async () => {
    const { rows } = await t.db.query<{ version: number }>(
      "select current_setting('server_version_num')::int as version",
    );
    expect(Math.floor((rows[0]?.version ?? 0) / 10_000)).toBe(17);
  });

  it('leaves no acting user behind on a connection that the pool hands out again', async () => {
    const db = await openPool(1);
    try {
      const inside = await runUnitOfWork(db, users.clinicAdmin, sessionOf);
      expect(inside.actor).toBe(users.clinicAdmin);

      // A transaction-local setting leaves '' (not null) on the session afterwards; current_actor_id()
      // reads that as nobody.
      const { rows } = await db.query<{ pid: number; raw: string | null; actor: string | null }>(
        "select pg_backend_pid() as pid, current_setting('app.actor_user_id', true) as raw, current_actor_id() as actor",
      );
      expect(rows).toEqual([{ pid: inside.pid, raw: '', actor: null }]);

      // The same after a unit of work that failed in the database: the connection was rolled back
      // before the pool reused it.
      await expect(
        runUnitOfWork(db, users.superAdmin, async (tx) => {
          await tx.query('select 1 / 0');
        }),
      ).rejects.toMatchObject({ code: '22012' });
      expect(await sessionOf(db)).toEqual({ pid: inside.pid, actor: null });
    } finally {
      await db.close();
    }
  });

  it('keeps the acting user of concurrent transactions apart', async () => {
    const db = await openPool(2);
    try {
      const firstStarted = deferred();
      const secondDone = deferred();
      const first = runUnitOfWork(db, users.clinicAdmin, async (tx) => {
        const before = await sessionOf(tx);
        firstStarted.resolve();
        await secondDone.promise;
        return { before, after: await sessionOf(tx) };
      });
      await firstStarted.promise;
      const second = await runUnitOfWork(db, users.superAdmin, sessionOf);
      const third = await db.transaction(sessionOf);
      secondDone.resolve();
      const { before, after } = await first;

      expect(second.pid).not.toBe(before.pid);
      expect(before.actor).toBe(users.clinicAdmin);
      expect(after.actor).toBe(users.clinicAdmin);
      expect(second.actor).toBe(users.superAdmin);
      // The connection the second transaction used, handed out again.
      expect(third).toEqual({ pid: second.pid, actor: null });
    } finally {
      await db.close();
    }
  });

  it('applies each migration once when two runners start at the same time', async () => {
    const fresh = await createTestDatabase({ migrate: false });
    const other = await openDatabase(fresh.url ?? '', { poolMax: 2, applicationName: 'cimhans-care-tests' });
    try {
      const [one, two] = await Promise.all([migrate(fresh.db), migrate(other)]);
      const names = (await readSqlFiles(sqlDirectories().migrations)).map((file) => file.name);

      expect([...one.applied, ...two.applied].sort()).toEqual(names);
      expect([...one.applied, ...one.alreadyApplied].sort()).toEqual(names);
      expect([...two.applied, ...two.alreadyApplied].sort()).toEqual(names);
      const { rows } = await fresh.db.query<{ n: number }>(
        'select count(*)::int as n from schema_migrations',
      );
      expect(rows).toEqual([{ n: names.length }]);
    } finally {
      await other.close();
      await fresh.close();
    }
  });

  it('closes all of its connections when the application shuts down', async () => {
    const apiConnections = async () =>
      (
        await t.db.query<{ n: number }>(
          `select count(*)::int as n from pg_stat_activity
            where datname = current_database() and application_name = 'cimhans-care-api'`,
        )
      ).rows[0]?.n;
    const config = loadConfig({ APP_ENV: 'test', DATABASE_URL: url, DATABASE_POOL_MAX: '3' });
    const module = await Test.createTestingModule({
      imports: [ConfigModule.forRoot(config), DatabaseModule.forRoot()],
    }).compile();
    const db = module.get<Database>(DATABASE);

    await Promise.all([1, 2, 3].map(() => db.query('select pg_sleep(0.2)')));
    expect(await apiConnections()).toBe(3);

    await module.close();
    await expect.poll(apiConnections, { timeout: 5_000 }).toBe(0);
  });
});
