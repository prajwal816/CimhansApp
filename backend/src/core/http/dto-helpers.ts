import { Transform } from 'class-transformer';
import { registerDecorator, ValidateIf, type ValidationOptions } from 'class-validator';

/** Removes surrounding white space from text fields before validation. */
export const Trim = () =>
  Transform(({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value));

/** Phone numbers in E.164 form, as the database checks them (users.phone_e164). */
export const E164_PHONE = /^\+[1-9][0-9]{7,14}$/;

/** Calendar dates as the API exchanges them (YYYY-MM-DD, clinic time). */
export const CALENDAR_DATE = /^\d{4}-\d{2}-\d{2}$/;

/** True for a calendar date that exists (2026-02-30 does not). */
export function isCalendarDate(value: unknown): value is string {
  if (typeof value !== 'string' || !CALENDAR_DATE.test(value)) {
    return false;
  }
  const date = new Date(`${value}T00:00:00Z`);
  return !Number.isNaN(date.getTime()) && date.toISOString().slice(0, 10) === value;
}

export function IsCalendarDate(options?: ValidationOptions) {
  return (object: object, propertyName: string) =>
    registerDecorator({
      name: 'isCalendarDate',
      target: object.constructor,
      propertyName,
      options: { message: `${propertyName} must be a date (YYYY-MM-DD)`, ...options },
      validator: { validate: (value: unknown) => isCalendarDate(value) },
    });
}

/** An optional field that may be left out but not set to null (its column has no empty value). */
export const NotNullWhenGiven = () => ValidateIf((_object: object, value: unknown) => value !== undefined);

/** Booleans in query strings: "true" and "false"; anything else fails validation. */
export const QueryBoolean = () =>
  Transform(({ value }: { value: unknown }) => (value === 'true' ? true : value === 'false' ? false : value));
