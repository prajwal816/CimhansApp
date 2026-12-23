import { type SqlExecutor } from './database';
import { all, first, qb } from './query';

/**
 * A clinic-wide whole-number policy value from system_settings (database/seed/reference). Values
 * come from CIMHANS (or are marked placeholders there); a missing one is a configuration error.
 */
export async function integerSetting(executor: SqlExecutor, key: string): Promise<number> {
  const row = await first(
    executor,
    qb.selectFrom('system_settings').select('value').where('key', '=', key).where('branch_id', 'is', null),
  );
  if (typeof row?.value !== 'number' || !Number.isSafeInteger(row.value)) {
    throw new Error(`system setting ${key} is missing or not a whole number`);
  }
  return row.value;
}

/**
 * Clinic-wide settings by key, as stored (JSON). Keys without a row are absent from the map; the
 * caller checks each value's shape, since a wrong one is a configuration error.
 */
export async function clinicSettings(
  executor: SqlExecutor,
  keys: readonly string[],
): Promise<ReadonlyMap<string, unknown>> {
  const rows = await all(
    executor,
    qb
      .selectFrom('system_settings')
      .select(['key', 'value'])
      .where('key', 'in', [...keys])
      .where('branch_id', 'is', null),
  );
  return new Map(rows.map((row) => [row.key, row.value]));
}

/** Thrown when a setting the API reads has the wrong shape: an internal error, logged by key. */
export const invalidSetting = (key: string) =>
  new Error(`system setting ${key} is missing or has the wrong shape`);
