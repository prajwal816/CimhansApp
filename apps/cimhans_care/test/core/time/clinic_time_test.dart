import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  // In the app, the localisation delegates load these.
  setUpAll(() => initializeDateFormatting('en'));

  test('instants are shown in Asia/Kolkata, UTC+05:30', () {
    final instant = DateTime.utc(2026, 12, 22, 11, 0);
    expect(ClinicTime.date(instant, 'en'), '22 Dec 2026');
    expect(ClinicTime.time(instant, 'en'), '4:30 PM');
    expect(ClinicTime.dateTime(instant, 'en'), '22 Dec 2026, 4:30 PM');
    expect(ClinicTime.weekdayDate(instant, 'en'), 'Tue, 22 Dec');
  });

  test('the clinic date changes at midnight in Kolkata, not in UTC', () {
    // 18:29 UTC is 23:59 in Kolkata; one minute later it is the next day there.
    expect(
      ClinicTime.date(DateTime.utc(2026, 12, 31, 18, 29), 'en'),
      '31 Dec 2026',
    );
    expect(
      ClinicTime.date(DateTime.utc(2026, 12, 31, 18, 30), 'en'),
      '1 Jan 2027',
    );
    expect(
      ClinicTime.day(DateTime.utc(2026, 12, 31, 18, 30)),
      DateTime.utc(2027, 1, 1),
    );
  });

  test('an instant given in another zone is converted, not reinterpreted', () {
    // The same instant as 11:00 UTC, expressed with an offset.
    final instant = DateTime.parse('2026-12-22T06:00:00-05:00');
    expect(ClinicTime.time(instant, 'en'), '4:30 PM');
  });

  test('times are 12-hour with AM and PM, midnight as 12:00 AM', () {
    expect(ClinicTime.time(DateTime.utc(2026, 6, 1, 18, 30), 'en'), '12:00 AM');
    expect(ClinicTime.time(DateTime.utc(2026, 6, 1, 6, 30), 'en'), '12:00 PM');
  });
}
