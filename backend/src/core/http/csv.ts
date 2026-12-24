/**
 * CSV for downloads that open in spreadsheets (RFC 4180, CRLF line ends, every field quoted).
 *
 * Spreadsheet formula injection: a cell that starts with = + - @, a tab or a carriage return can
 * be run as a formula when the file is opened. Such cells get a leading apostrophe, which
 * spreadsheets show as text (OWASP, CSV injection).
 */

const FORMULA_START = /^[=+\-@\t\r]/;

export type CsvValue = string | number | boolean | null | undefined;

/** One field: neutralised, quoted, inner quotes doubled. */
export function csvField(value: CsvValue): string {
  if (value === null || value === undefined) {
    return '""';
  }
  let text = String(value);
  if (FORMULA_START.test(text)) {
    text = `'${text}`;
  }
  return `"${text.replace(/"/g, '""')}"`;
}

/** A whole file: the header row, then one row per record. Starts with a BOM so spreadsheets read UTF-8. */
export function toCsv(header: readonly string[], rows: readonly (readonly CsvValue[])[]): string {
  const lines = [header, ...rows].map((row) => row.map(csvField).join(','));
  return `\uFEFF${lines.join('\r\n')}\r\n`;
}
