import { readdir } from 'node:fs/promises';
import { type Database } from '../../src/core/database/database';
import { migrate } from '../../src/core/database/database-setup';
import { sqlDirectories } from '../../src/core/database/sql-paths';
import { createTestDatabase, type TestDatabase } from '../helpers/test-database';

describe('database schema', () => {
  let testDb: TestDatabase;
  let db: Database;

  beforeAll(async () => {
    testDb = await createTestDatabase();
    db = testDb.db;
  });
  afterAll(() => testDb?.close());

  it('applies every migration exactly once', async () => {
    const files = (await readdir(sqlDirectories().migrations)).filter((name) => name.endsWith('.sql')).sort();
    const again = await migrate(db);
    expect(again).toEqual({ applied: [], alreadyApplied: files });
    const history = await db.query<{ key: string }>('select key from schema_migrations order by key');
    expect(history.rows.map((row) => row.key)).toEqual(files);
  });

  it('gives every table a primary key', async () => {
    const result = await db.query(`
      select t.table_name from information_schema.tables t
      where t.table_schema = 'public' and t.table_type = 'BASE TABLE'
        and not exists (select 1 from information_schema.table_constraints c
                        where c.table_schema = t.table_schema and c.table_name = t.table_name
                          and c.constraint_type = 'PRIMARY KEY')`);
    expect(result.rows).toEqual([]);
  });

  it('stores instants with a time zone and money as integer paise', async () => {
    const naive = await db.query(`
      select table_name, column_name from information_schema.columns
      where table_schema = 'public' and data_type in ('timestamp without time zone', 'real', 'double precision', 'money')`);
    expect(naive.rows).toEqual([]);

    const money = await db.query<{ data_type: string }>(`
      select data_type from information_schema.columns
      where table_schema = 'public' and column_name like '%paise'`);
    expect(money.rows.length).toBeGreaterThan(0);
    expect(new Set(money.rows.map((row) => row.data_type))).toEqual(new Set(['integer']));
  });

  it('makes the record-keeping tables append-only', async () => {
    const result = await db.query<{ table_name: string }>(`
      select distinct c.relname as table_name
      from pg_trigger t
      join pg_class c on c.oid = t.tgrelid
      join pg_proc p on p.oid = t.tgfoid
      where p.proname = 'forbid_update_delete' and not t.tgisinternal
      order by 1`);
    expect(result.rows.map((row) => row.table_name)).toEqual(
      expect.arrayContaining([
        'appointment_history',
        'audit_logs',
        'consent_records',
        'messages',
        'task_feedback',
        'task_submissions',
        'therapy_plan_revisions',
      ]),
    );
  });

  it('uses btree_gist for the double-booking constraints', async () => {
    const extension = await db.query("select 1 from pg_extension where extname = 'btree_gist'");
    expect(extension.rows).toHaveLength(1);
    const constraints = await db.query<{ conname: string }>(
      "select conname from pg_constraint where contype = 'x' order by conname",
    );
    expect(constraints.rows.map((row) => row.conname)).toEqual([
      'appointments_no_patient_overlap',
      'appointments_no_therapist_overlap',
      'availability_no_overlap',
    ]);
  });
});
