/**
 * Last line of defence for text that reaches the logs (error messages): removes bearer tokens,
 * e-mail addresses and phone numbers. Logs must never contain personal or clinical data in the
 * first place — request bodies, query strings and headers are not logged at all.
 */
const BEARER = /Bearer\s+[A-Za-z0-9._~+/-]+=*/gi;
const EMAIL = /[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g;
// 10–15 digits, optionally with a leading + and single spaces; never inside UUIDs or other ids.
const PHONE = /(?<![\w-])\+?\d(?: ?\d){9,14}(?![\w-])/g;

export function redact(text: string): string {
  return text.replace(BEARER, 'Bearer [redacted]').replace(EMAIL, '[email]').replace(PHONE, '[number]');
}
