import { type SqlExecutor } from '../../core/database/database';
import { AppError } from '../../core/errors/problem-details';

export const BranchErrors = {
  unknown: () =>
    new AppError(422, 'invalid_reference', 'A record this request refers to does not exist.', undefined, [
      { field: 'branchCode', message: 'branchCode does not name an active branch' },
    ]),
  needed: () =>
    new AppError(422, 'missing_value', 'A required value is missing.', undefined, [
      { field: 'branchCode', message: 'the clinic has several branches: name one' },
    ]),
};

/**
 * The id of the active branch named by code; without a code, the clinic's only active branch.
 * With several active branches a code is required, so nothing is filed under a guessed branch.
 */
export async function resolveBranch(tx: SqlExecutor, code: string | undefined): Promise<string> {
  const { rows } = await tx.query<{ id: string }>(
    code
      ? 'select id from clinic_branches where code = $1 and is_active'
      : 'select id from clinic_branches where is_active order by code limit 2',
    code ? [code] : [],
  );
  if (code) {
    if (!rows[0]) {
      throw BranchErrors.unknown();
    }
    return rows[0].id;
  }
  if (rows.length !== 1) {
    throw rows.length === 0 ? BranchErrors.unknown() : BranchErrors.needed();
  }
  return rows[0]!.id;
}
