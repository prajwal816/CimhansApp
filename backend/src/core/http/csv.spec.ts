import { csvField, toCsv } from './csv';

describe('CSV', () => {
  it('quotes every field and doubles inner quotes', () => {
    expect(csvField('plain')).toBe('"plain"');
    expect(csvField('a "quoted" word')).toBe('"a ""quoted"" word"');
    expect(csvField('one,two')).toBe('"one,two"');
    expect(csvField('line\nbreak')).toBe('"line\nbreak"');
    expect(csvField(42)).toBe('"42"');
    expect(csvField(true)).toBe('"true"');
    expect(csvField(null)).toBe('""');
    expect(csvField(undefined)).toBe('""');
  });

  it.each(['=1+1', '+1', '-1', '@SUM(A1)', '\tcmd', '\rcmd', '=HYPERLINK("http://example.com")'])(
    'neutralises the formula-like cell %j',
    (value) => {
      const field = csvField(value);
      expect(field.startsWith(`"'`)).toBe(true);
      expect(field.slice(2, -1)).toBe(value.replace(/"/g, '""'));
    },
  );

  it('leaves cells that only contain formula characters later alone', () => {
    expect(csvField('a=b')).toBe('"a=b"');
    expect(csvField('2026-12-24T10:00:00+05:30')).toBe('"2026-12-24T10:00:00+05:30"');
  });

  it('writes a file with a BOM, a header and CRLF line ends', () => {
    expect(
      toCsv(
        ['id', 'action'],
        [
          ['1', 'service.update'],
          ['2', '=bad'],
        ],
      ),
    ).toBe('\uFEFF"id","action"\r\n"1","service.update"\r\n"2","\'=bad"\r\n');
    expect(toCsv(['id'], [])).toBe('\uFEFF"id"\r\n');
  });
});
