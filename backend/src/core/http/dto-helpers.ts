import { Transform } from 'class-transformer';

/** Removes surrounding white space from text fields before validation. */
export const Trim = () =>
  Transform(({ value }: { value: unknown }) => (typeof value === 'string' ? value.trim() : value));

/** Phone numbers in E.164 form, as the database checks them (users.phone_e164). */
export const E164_PHONE = /^\+[1-9][0-9]{7,14}$/;
