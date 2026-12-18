import { randomUUID } from 'node:crypto';
import { type SqlExecutor } from '../../src/core/database/database';
import { appointments, guardianLinks, patients, therapists, users } from '../helpers/fixtures';
import {
  actAs,
  createTestDatabase,
  expectSqlState,
  inRollback,
  type TestDatabase,
} from '../helpers/test-database';

interface Booking {
  patientId: string;
  therapistId: string;
  serviceCode: string;
  startsAt: Date;
  minutes?: number;
  status?: 'pending' | 'confirmed';
  bookedVia?: 'parent_app' | 'therapist_app' | 'front_desk';
  requestedBy?: string;
  withHold?: boolean;
  id?: string;
}

const INSERT_APPOINTMENT = `
  insert into appointments (id, branch_id, patient_id, service_id, therapist_profile_id, mode, starts_at, ends_at,
                            status, booked_via, requested_by_user_id, hold_expires_at, confirmed_at, confirmed_by)
  select $1::uuid, b.id, $2::uuid, s.id, $3::uuid, 'in_person', $4::timestamptz,
         $4::timestamptz + make_interval(mins => $5::int), $6::text, $7::text, $8::uuid,
         case when $9::boolean then now() + interval '24 hours' end,
         case when $6::text = 'confirmed' then now() end,
         case when $6::text = 'confirmed' then $8::uuid end
  from clinic_branches b, services s
  where b.code = 'nizampet' and s.code = $10`;

function bookingParams(booking: Booking): unknown[] {
  const status = booking.status ?? 'confirmed';
  return [
    booking.id ?? randomUUID(),
    booking.patientId,
    booking.therapistId,
    booking.startsAt.toISOString(),
    booking.minutes ?? 45,
    status,
    booking.bookedVia ?? 'front_desk',
    booking.requestedBy ?? users.frontDesk,
    booking.withHold ?? status === 'pending',
    booking.serviceCode,
  ];
}

const book = (tx: SqlExecutor, booking: Booking) => tx.query(INSERT_APPOINTMENT, bookingParams(booking));

const minutesAfter = (date: Date, minutes: number) => new Date(date.getTime() + minutes * 60_000);

describe('scheduling rules (database)', () => {
  let testDb: TestDatabase;
  /** Next Monday 10:00–10:45 clinic time: Child One with the speech therapist (confirmed). */
  let slotStart: Date;
  let slotEnd: Date;

  beforeAll(async () => {
    testDb = await createTestDatabase({ seeds: ['reference', 'dev'] });
    const slot = await testDb.db.query<{ starts_at: Date; ends_at: Date }>(
      'select starts_at, ends_at from appointments where id = $1',
      [appointments.nextWeek],
    );
    slotStart = slot.rows[0]!.starts_at;
    slotEnd = slot.rows[0]!.ends_at;
  });
  afterAll(() => testDb?.close());

  it('never double-books a therapist, even for a different patient', () =>
    inRollback(testDb.db, async (tx) => {
      const sql = INSERT_APPOINTMENT;
      const overlapping = bookingParams({
        patientId: patients.childTwo,
        therapistId: therapists.speech,
        serviceCode: 'speech_language_therapy',
        startsAt: minutesAfter(slotStart, 30),
      });
      await expectSqlState(tx, '23P01', sql, overlapping);
    }));

  it('never double-books a patient, even with a different therapist', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(
        tx,
        '23P01',
        INSERT_APPOINTMENT,
        bookingParams({
          patientId: patients.childOne,
          therapistId: therapists.clinicalDirector,
          serviceCode: 'psychological_assessment',
          startsAt: minutesAfter(slotStart, -30),
          minutes: 60,
        }),
      );
    }));

  it('allows back-to-back appointments', () =>
    inRollback(testDb.db, async (tx) => {
      await book(tx, {
        patientId: patients.childTwo,
        therapistId: therapists.speech,
        serviceCode: 'speech_language_therapy',
        startsAt: slotEnd,
      });
    }));

  it('frees the slot when an appointment is cancelled', () =>
    inRollback(testDb.db, async (tx) => {
      await tx.query(
        "update appointments set status = 'cancelled', cancelled_at = now(), cancellation_reason_code = 'clinic_request' where id = $1",
        [appointments.nextWeek],
      );
      await book(tx, {
        patientId: patients.childTwo,
        therapistId: therapists.speech,
        serviceCode: 'speech_language_therapy',
        startsAt: slotStart,
      });
    }));

  it('allows only the status changes of the appointment state machine', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(tx, 'CH004', "update appointments set status = 'confirmed' where id = $1", [
        appointments.lastWeek,
      ]);
      await expectSqlState(
        tx,
        'CH004',
        "update appointments set status = 'completed', completed_at = now(), checked_in_at = now(), started_at = now() where id = $1",
        [appointments.nextWeek],
      );
      await expectSqlState(tx, 'CH002', 'delete from appointments where id = $1', [appointments.lastWeek]);
    }));

  it('records every status change with the acting user and reason, append-only', () =>
    inRollback(testDb.db, async (tx) => {
      const before = await tx.query<{ version: number }>('select version from appointments where id = $1', [
        appointments.nextWeek,
      ]);
      await actAs(tx, users.frontDesk, 'Family arrived early');
      await tx.query("update appointments set status = 'checked_in', checked_in_at = now() where id = $1", [
        appointments.nextWeek,
      ]);

      const history = await tx.query<{
        from_status: string;
        to_status: string;
        changed_by: string;
        reason: string;
      }>(
        `select from_status, to_status, changed_by, reason from appointment_history
          where appointment_id = $1 order by id desc limit 1`,
        [appointments.nextWeek],
      );
      expect(history.rows[0]).toEqual({
        from_status: 'confirmed',
        to_status: 'checked_in',
        changed_by: users.frontDesk,
        reason: 'Family arrived early',
      });
      const after = await tx.query<{ version: number }>('select version from appointments where id = $1', [
        appointments.nextWeek,
      ]);
      expect(after.rows[0]!.version).toBe(before.rows[0]!.version + 1);

      await expectSqlState(tx, 'CH001', "update appointment_history set reason = 'edited'");
      await expectSqlState(tx, 'CH001', 'delete from appointment_history');
    }));

  it('lets parents request bookings only through a verified link that allows booking', () =>
    inRollback(testDb.db, async (tx) => {
      const request = (
        patientId: string,
        parentId: string,
        serviceCode: string,
        therapistId: string,
        offset: number,
      ) =>
        bookingParams({
          patientId,
          therapistId,
          serviceCode,
          startsAt: minutesAfter(slotStart, offset),
          status: 'pending',
          bookedVia: 'parent_app',
          requestedBy: parentId,
        });

      // Pending guardian link: refused.
      await expectSqlState(
        tx,
        'CH006',
        INSERT_APPOINTMENT,
        request(
          patients.childTwo,
          users.parentTwo,
          'speech_language_therapy',
          therapists.speech,
          2 * 24 * 60,
        ),
      );
      // Service parents may not book directly: refused.
      await expectSqlState(
        tx,
        'CH006',
        INSERT_APPOINTMENT,
        request(
          patients.childOne,
          users.parentOne,
          'psychological_assessment',
          therapists.clinicalDirector,
          24 * 60,
        ),
      );
      // Parents only ever create pending requests.
      await expectSqlState(
        tx,
        'CH004',
        INSERT_APPOINTMENT,
        bookingParams({
          patientId: patients.childOne,
          therapistId: therapists.speech,
          serviceCode: 'speech_language_therapy',
          startsAt: minutesAfter(slotStart, 2 * 24 * 60),
          status: 'confirmed',
          bookedVia: 'parent_app',
          requestedBy: users.parentOne,
        }),
      );
      // Verified link with can_book: accepted as a pending request holding the slot.
      await tx.query(
        INSERT_APPOINTMENT,
        request(
          patients.childOne,
          users.parentOne,
          'speech_language_therapy',
          therapists.speech,
          2 * 24 * 60,
        ),
      );
      // The same parent once booking is switched off for their link: refused.
      await tx.query('update guardian_relationships set can_book = false where id = $1', [
        guardianLinks.childOneParentOne,
      ]);
      await expectSqlState(
        tx,
        'CH006',
        INSERT_APPOINTMENT,
        request(
          patients.childOne,
          users.parentOne,
          'speech_language_therapy',
          therapists.speech,
          4 * 24 * 60,
        ),
      );
    }));

  it('requires a hold expiry on pending requests and a matching booking channel', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(
        tx,
        '23514',
        INSERT_APPOINTMENT,
        bookingParams({
          patientId: patients.childOne,
          therapistId: therapists.speech,
          serviceCode: 'speech_language_therapy',
          startsAt: minutesAfter(slotStart, 2 * 24 * 60),
          status: 'pending',
          withHold: false,
        }),
      );
      await expectSqlState(
        tx,
        'CH003',
        INSERT_APPOINTMENT,
        bookingParams({
          patientId: patients.childOne,
          therapistId: therapists.speech,
          serviceCode: 'speech_language_therapy',
          startsAt: minutesAfter(slotStart, 2 * 24 * 60),
          bookedVia: 'front_desk',
          requestedBy: users.parentOne,
        }),
      );
    }));

  it('lets therapists book only for patients assigned to them, and only approved therapists be booked', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(
        tx,
        'CH006',
        INSERT_APPOINTMENT,
        bookingParams({
          patientId: patients.childOne,
          therapistId: therapists.trainee,
          serviceCode: 'behaviour_therapy',
          startsAt: minutesAfter(slotStart, 2 * 24 * 60),
          minutes: 60,
          bookedVia: 'therapist_app',
          requestedBy: users.traineeTherapist,
        }),
      );
      await expectSqlState(
        tx,
        'CH003',
        INSERT_APPOINTMENT,
        bookingParams({
          patientId: patients.childOne,
          therapistId: therapists.speech,
          serviceCode: 'occupational_therapy',
          startsAt: minutesAfter(slotStart, 2 * 24 * 60),
        }),
      );
      await tx.query('update therapist_profiles set clinical_access_revoked_at = now() where id = $1', [
        therapists.speech,
      ]);
      await expectSqlState(
        tx,
        'CH005',
        INSERT_APPOINTMENT,
        bookingParams({
          patientId: patients.childOne,
          therapistId: therapists.speech,
          serviceCode: 'speech_language_therapy',
          startsAt: minutesAfter(slotStart, 2 * 24 * 60),
        }),
      );
    }));

  it('reschedules in one transaction: the old slot is released and points to the new appointment', () =>
    inRollback(testDb.db, async (tx) => {
      const replacementId = randomUUID();
      await tx.query("update appointments set status = 'rescheduled', rescheduled_to_id = $2 where id = $1", [
        appointments.nextWeek,
        replacementId,
      ]);
      // Overlaps the old time: allowed, because the old appointment no longer holds the slot.
      await book(tx, {
        id: replacementId,
        patientId: patients.childOne,
        therapistId: therapists.speech,
        serviceCode: 'speech_language_therapy',
        startsAt: minutesAfter(slotStart, 15),
      });
      await tx.exec('set constraints all immediate'); // the deferred link is valid
    }));

  it('rejects a reschedule that points to an appointment that was never created', () =>
    inRollback(testDb.db, async (tx) => {
      await tx.query("update appointments set status = 'rescheduled', rescheduled_to_id = $2 where id = $1", [
        appointments.nextWeek,
        randomUUID(),
      ]);
      await expectSqlState(tx, '23503', 'set constraints all immediate');
    }));

  it('keeps services unbookable until the clinic sets a duration', () =>
    inRollback(testDb.db, async (tx) => {
      await expectSqlState(
        tx,
        '23514',
        "update services set bookable_by_parent = true where code = 'memory_clinic'",
      );
    }));

  it('rejects overlapping weekly availability for the same therapist', () =>
    inRollback(testDb.db, async (tx) => {
      const rule = `
        insert into availability (therapist_profile_id, branch_id, weekday, start_time, end_time, effective_from)
        select $1, id, 1, $2::time, $3::time, clinic_today() from clinic_branches where code = 'nizampet'`;
      await expectSqlState(tx, '23P01', rule, [therapists.speech, '12:00', '14:00']);
      await tx.query(rule, [therapists.speech, '13:00', '14:00']);
    }));
});
