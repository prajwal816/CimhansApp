import path from 'node:path';
import { sql } from 'kysely';
import { format, resolveConfig } from 'prettier';
import { all, execute, first, qb } from '../../src/core/database/query';
import { generateSchemaTypes, SCHEMA_TYPES_FILE } from '../../src/core/database/schema-types';
import { createTestDatabase, inRollback, type TestDatabase } from '../helpers/test-database';

describe('Generated table types and the query builder', () => {
  let t: TestDatabase;

  beforeAll(async () => {
    t = await createTestDatabase({ seeds: ['reference'] });
  });
  afterAll(() => t?.close());

  // `npm run db:types` runs this test with --update, which rewrites the file from the migrations.
  it('schema.generated.ts matches the migrations', async () => {
    const target = path.resolve(__dirname, '..', '..', SCHEMA_TYPES_FILE);
    const generated = await format(await generateSchemaTypes(t.db), {
      ...(await resolveConfig(target)),
      filepath: target,
    });
    await expect(generated, 'Run `npm run db:types` in backend/ and commit the result.').toMatchFileSnapshot(
      target,
    );
  });

  it('reads bigint as a number and dates and intervals as text on every driver', async () => {
    const row = await first(
      t.db,
      qb.selectNoFrom([
        sql<number>`5::int8`.as('big'),
        sql<number>`(select count(*) from roles)`.as('roleCount'),
        sql<string>`date '2026-12-22'`.as('day'),
        sql<string>`interval '90 minutes'`.as('span'),
        sql<Date>`timestamptz '2026-12-22T04:30:00Z'`.as('instant'),
      ]),
    );
    expect(row).toEqual({
      big: 5,
      roleCount: 8,
      day: '2026-12-22',
      span: '01:30:00',
      instant: new Date('2026-12-22T04:30:00Z'),
    });
  });

  it('sends values as parameters, never inside the statement', async () => {
    const hostile = "x' or '1'='1";
    const query = qb.selectFrom('roles').select('key').where('key', '=', hostile);
    const compiled = query.compile();
    expect(compiled.sql).toBe('select "key" from "roles" where "key" = $1');
    expect(compiled.parameters).toEqual([hostile]);
    expect(await all(t.db, query)).toEqual([]);
  });

  it('runs inside a transaction and reports changed rows', async () => {
    await inRollback(t.db, async (tx) => {
      const changed = await execute(
        tx,
        qb
          .updateTable('system_settings')
          .set({ description: 'changed in a rolled-back test' })
          .where('key', '=', 'invitations.expiry_hours'),
      );
      expect(changed).toBe(1);
      const setting = await first(
        tx,
        qb
          .selectFrom('system_settings')
          .select(['value', 'description'])
          .where('key', '=', 'invitations.expiry_hours'),
      );
      expect(setting).toEqual({ value: 72, description: 'changed in a rolled-back test' });
    });
  });
});
