import { sqlStateOf } from '../database/database';
import { AppError } from './problem-details';

/**
 * Maps database errors to API errors. The CH0xx codes are raised by the schema's rule triggers
 * (see database/migrations/0001). They are defence in depth: services check first, so one
 * reaching this mapper means a check is missing in the API — it is still answered safely.
 * Messages never include database details or values.
 */
const MAPPINGS: Readonly<Record<string, readonly [status: number, code: string, title: string]>> = {
  '23505': [409, 'already_exists', 'A record with these details already exists.'],
  '23P01': [409, 'time_unavailable', 'This time is no longer available. Please choose another.'],
  '23503': [422, 'invalid_reference', 'A record this request refers to does not exist.'],
  '23514': [422, 'rule_violated', 'The information breaks a data rule.'],
  '23502': [422, 'missing_value', 'A required value is missing.'],
  '22P02': [400, 'bad_request', 'The request is not valid.'],
  '40001': [503, 'retry', 'The request clashed with another change. Please try again.'],
  '40P01': [503, 'retry', 'The request clashed with another change. Please try again.'],
  CH001: [409, 'record_append_only', 'This record cannot be changed.'],
  CH002: [409, 'record_immutable', 'This record can no longer be changed.'],
  CH003: [422, 'account_type_mismatch', 'This action does not fit the account involved.'],
  CH004: [409, 'invalid_status_change', 'This change is not allowed in the record\u2019s current state.'],
  CH005: [403, 'approval_required', 'This needs approval from another authorised person.'],
  // Existence hiding: a missing relationship to a patient looks the same as a missing record.
  CH006: [404, 'not_found', 'The requested resource was not found.'],
};

export function mapDatabaseError(error: unknown): AppError | undefined {
  const sqlState = sqlStateOf(error);
  const mapping = sqlState ? MAPPINGS[sqlState] : undefined;
  return mapping ? new AppError(mapping[0], mapping[1], mapping[2]) : undefined;
}
