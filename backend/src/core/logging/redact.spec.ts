import { redact } from './redact';

describe('redact', () => {
  it('removes bearer tokens', () => {
    expect(redact('Authorization: Bearer eyJhbGciOiJSUzI1NiJ9.eyJzdWIiOiIxIn0.c2lnbmF0dXJl')).toBe(
      'Authorization: Bearer [redacted]',
    );
    expect(redact('bearer abc.def-ghi_jkl==')).toBe('Bearer [redacted]');
  });

  it('removes e-mail addresses', () => {
    expect(redact('lookup failed for parent.one+test@example.com today')).toBe(
      'lookup failed for [email] today',
    );
  });

  it('removes phone numbers in common Indian formats', () => {
    expect(redact('call +91 98765 43210 now')).toBe('call [number] now');
    expect(redact('call +919876543210 now')).toBe('call [number] now');
    expect(redact('call 9876543210 now')).toBe('call [number] now');
  });

  it('keeps ids, dates and short numbers that are needed to debug', () => {
    const text =
      'request 3f2c1a9e-4b7d-4c1e-9a2b-1234567890ab patient CIM-2026-000001 at 2026-12-18T10:00:00Z port 5432 code CH006';
    expect(redact(text)).toBe(text);
  });
});
