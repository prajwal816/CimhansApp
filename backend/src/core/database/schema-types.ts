import { type SqlExecutor } from './database';

/**
 * Generates the table types used by the Kysely query builder (ADR-003) from a migrated database.
 * The SQL migrations stay authoritative; `npm run db:types` (test/database/schema-types.spec.ts
 * with --update) writes schema.generated.ts, and the same test fails when the two disagree.
 */
export const SCHEMA_TYPES_FILE = 'src/core/database/schema.generated.ts';

interface ColumnRow {
  table_name: string;
  column_name: string;
  udt_name: string;
  nullable: boolean;
  has_default: boolean;
  generated_always: boolean;
}

/**
 * TypeScript types of the values the drivers return. database.ts configures node-postgres and
 * PGlite to agree: bigint as number, date and interval as text.
 */
const SCALARS: Readonly<Record<string, string>> = {
  bool: 'boolean',
  int2: 'number',
  int4: 'number',
  int8: 'number',
  float4: 'number',
  float8: 'number',
  numeric: 'string',
  uuid: 'string',
  text: 'string',
  varchar: 'string',
  bpchar: 'string',
  inet: 'string',
  date: 'string',
  time: 'string',
  interval: 'string',
  xid8: 'string',
  tstzrange: 'string',
  daterange: 'string',
  timestamptz: 'Timestamp',
  bytea: 'Bytes',
  jsonb: 'Json',
  json: 'Json',
};

/** Bookkeeping of the migration runner, not application data. */
const INTERNAL_TABLES = new Set(['schema_migrations', 'schema_seeds']);

function typeOf(column: ColumnRow): string {
  const array = column.udt_name.startsWith('_');
  const scalar = SCALARS[array ? column.udt_name.slice(1) : column.udt_name];
  if (!scalar) {
    throw new Error(
      `${column.table_name}.${column.column_name} has type ${column.udt_name}, which schema-types.ts does not map yet`,
    );
  }
  if (array && (scalar === 'Json' || scalar === 'Bytes' || scalar === 'Timestamp')) {
    throw new Error(`${column.table_name}.${column.column_name}: arrays of ${scalar} are not supported`);
  }
  const base = array ? `${scalar}[]` : scalar;
  const value = column.nullable ? `${base} | null` : base;
  if (column.generated_always) {
    return `GeneratedAlways<${value}>`;
  }
  return column.has_default ? `Generated<${value}>` : value;
}

const pascalCase = (name: string) =>
  name
    .split('_')
    .map((part) => part.charAt(0).toUpperCase() + part.slice(1))
    .join('');

export async function generateSchemaTypes(db: SqlExecutor): Promise<string> {
  const { rows } = await db.query<ColumnRow>(
    `select c.table_name, c.column_name, c.udt_name,
            c.is_nullable = 'YES' as nullable,
            (c.column_default is not null or c.is_identity = 'YES') as has_default,
            (c.is_generated = 'ALWAYS' or c.identity_generation = 'ALWAYS') as generated_always
       from information_schema.columns c
       join information_schema.tables t on t.table_schema = c.table_schema and t.table_name = c.table_name
      where c.table_schema = 'public' and t.table_type in ('BASE TABLE', 'VIEW')
      order by c.table_name, c.ordinal_position`,
  );

  const tables = new Map<string, ColumnRow[]>();
  for (const row of rows) {
    if (!INTERNAL_TABLES.has(row.table_name)) {
      tables.set(row.table_name, [...(tables.get(row.table_name) ?? []), row]);
    }
  }

  const lines = [
    '/**',
    ' * Table types for the Kysely query builder, generated from database/migrations by',
    ' * `npm run db:types`. Do not edit: test/database/schema-types.spec.ts fails when this file and',
    ' * the migrations disagree.',
    ' */',
    "import { type ColumnType } from 'kysely';",
    '',
    '/** A column the database fills in when an insert leaves it out (unwraps column types). */',
    'export type Generated<T> =',
    '  T extends ColumnType<infer S, infer I, infer U> ? ColumnType<S, I | undefined, U> : ColumnType<T, T | undefined, T>;',
    '',
    '/** A column only the database writes (identity always, generated columns). */',
    'export type GeneratedAlways<T> =',
    '  T extends ColumnType<infer S, infer _I, infer _U> ? ColumnType<S, never, never> : ColumnType<T, never, never>;',
    '',
    '/** timestamptz: read as a Date; written as a Date or ISO 8601 text. */',
    'export type Timestamp = ColumnType<Date, Date | string, Date | string>;',
    '',
    '/** jsonb: read as parsed JSON; written as JSON text (JSON.stringify). */',
    'export type Json = ColumnType<unknown, string, string>;',
    '',
    '/** bytea */',
    'export type Bytes = Uint8Array;',
  ];
  for (const [table, columns] of tables) {
    lines.push('', `export interface ${pascalCase(table)}Table {`);
    for (const column of columns) {
      lines.push(`  ${column.column_name}: ${typeOf(column)};`);
    }
    lines.push('}');
  }
  lines.push('', 'export interface DB {');
  for (const table of tables.keys()) {
    lines.push(`  ${table}: ${pascalCase(table)}Table;`);
  }
  lines.push('}', '');
  return lines.join('\n');
}
