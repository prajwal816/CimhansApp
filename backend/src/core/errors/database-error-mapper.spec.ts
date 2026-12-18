import { mapDatabaseError } from './database-error-mapper';

/** The shape of errors thrown by pg and PGlite. */
const databaseError = (code: string, message = 'details that must not reach the client') =>
  Object.assign(new Error(message), { severity: 'ERROR', code });

describe('mapDatabaseError', () => {
  it.each([
    ['23505', 409, 'already_exists'],
    ['23P01', 409, 'time_unavailable'],
    ['23503', 422, 'invalid_reference'],
    ['23514', 422, 'rule_violated'],
    ['23502', 422, 'missing_value'],
    ['22P02', 400, 'bad_request'],
    ['40001', 503, 'retry'],
    ['40P01', 503, 'retry'],
    ['CH001', 409, 'record_append_only'],
    ['CH002', 409, 'record_immutable'],
    ['CH003', 422, 'account_type_mismatch'],
    ['CH004', 409, 'invalid_status_change'],
    ['CH005', 403, 'approval_required'],
  ])('maps SQLSTATE %s to %i %s', (sqlState, status, code) => {
    expect(mapDatabaseError(databaseError(sqlState))).toMatchObject({ status, code });
  });

  it('answers a missing relationship to a patient exactly like a missing record', () => {
    const mapped = mapDatabaseError(databaseError('CH006'));
    expect(mapped).toMatchObject({
      status: 404,
      code: 'not_found',
      title: 'The requested resource was not found.',
    });
  });

  it('never copies the database message into the API error', () => {
    const mapped = mapDatabaseError(
      databaseError('CH004', 'appointment 1234 cannot move from completed to pending'),
    );
    expect(JSON.stringify(mapped)).not.toContain('1234');
    expect(mapped?.detail).toBeUndefined();
  });

  it('leaves other errors to the generic 500 handling', () => {
    expect(mapDatabaseError(databaseError('57014'))).toBeUndefined();
    expect(
      mapDatabaseError(Object.assign(new Error('not from the database'), { code: 'CH006' })),
    ).toBeUndefined();
    expect(
      mapDatabaseError(Object.assign(new Error('system error'), { code: 'ECONNREFUSED', severity: 'ERROR' })),
    ).toBeUndefined();
    expect(mapDatabaseError('CH006')).toBeUndefined();
    expect(mapDatabaseError(undefined)).toBeUndefined();
  });
});
