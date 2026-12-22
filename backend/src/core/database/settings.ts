import { type SqlExecutor } from './database';
import { first, qb } from './query';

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
