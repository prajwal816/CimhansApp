/**
 * SQL fragments shared by the dashboard queries. Constant text only: values always travel as
 * parameters. Clinic time is Asia/Kolkata, as clinic_today() (migration 0001).
 */

/** A patient's name as the family registered it (alias p = patient_profiles). */
export const DISPLAY_NAME = `concat_ws(' ', coalesce(p.preferred_name, p.first_name), p.last_name)`;

/** Monday of the current week, clinic time. */
export const WEEK_START = `date_trunc('week', clinic_today()::timestamp)::date`;

/** Sunday of the current week, clinic time. */
export const WEEK_END = `(${WEEK_START} + 6)`;

/** The instant a clinic date (an SQL date expression) begins. */
const dayStart = (date: string) => `((${date})::timestamp at time zone 'Asia/Kolkata')`;

/**
 * A timestamptz column falls on the clinic dates from … to (inclusive). Compares instants, so an
 * index on the column can be used.
 */
export const onClinicDates = (column: string, from: string, to: string = from) =>
  `(${column} >= ${dayStart(from)} and ${column} < ${dayStart(`(${to}) + 1`)})`;

/** Appointment statuses counted as confirmed: also those since attended, completed or missed. */
export const confirmedStatus = (column: string) =>
  `${column} in ('confirmed', 'checked_in', 'in_progress', 'completed', 'no_show')`;
