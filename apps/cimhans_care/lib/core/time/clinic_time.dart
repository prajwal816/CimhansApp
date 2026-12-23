import 'package:intl/intl.dart';

/// Dates and times as the clinic reads them: Asia/Kolkata, which is UTC+05:30 all year (India
/// has no daylight saving time). The API sends instants in UTC; screens show them through these
/// functions whatever time zone the device is set to (AGENTS.md: "Dates and times shown in
/// Asia/Kolkata").
abstract final class ClinicTime {
  static const Duration utcOffset = Duration(hours: 5, minutes: 30);

  /// The clinic's wall-clock reading of [instant]: a UTC [DateTime] whose fields are the date
  /// and time in Asia/Kolkata. Only for formatting and for comparing calendar days, never for
  /// arithmetic with other instants.
  static DateTime wallClock(DateTime instant) => instant.toUtc().add(utcOffset);

  /// The calendar day of [instant] in Asia/Kolkata, at midnight (as a UTC [DateTime]).
  static DateTime day(DateTime instant) {
    final local = wallClock(instant);
    return DateTime.utc(local.year, local.month, local.day);
  }

  /// A clinic calendar date as the API sends it (`2026-12-21`), at midnight (as a UTC
  /// [DateTime], like [day]). Throws [FormatException] for anything else.
  static DateTime calendarDate(String isoDate) {
    final match = _isoDate.firstMatch(isoDate);
    if (match == null) {
      throw FormatException('Not a calendar date', isoDate);
    }
    final day = DateTime.utc(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
    if (day.month != int.parse(match.group(2)!)) {
      throw FormatException('Not a calendar date', isoDate);
    }
    return day;
  }

  static final RegExp _isoDate = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// The day of a [calendarDate] or [day]: for example "21 Dec".
  static String dayMonth(DateTime day, String locale) =>
      DateFormat('d MMM', locale).format(day);

  /// The day of the month of a [calendarDate] or [day]: for example "21".
  static String dayOfMonth(DateTime day, String locale) =>
      DateFormat('d', locale).format(day);

  /// The weekday of a [calendarDate] or [day]: for example "Mon".
  static String shortWeekday(DateTime day, String locale) =>
      DateFormat('EEE', locale).format(day);

  /// A [calendarDate] or [day] in full: for example "Monday 21 December".
  static String fullDay(DateTime day, String locale) =>
      DateFormat('EEEE d MMMM', locale).format(day);

  /// The name of an ISO 8601 weekday (1 = Monday … 7 = Sunday): for example "Monday".
  static String weekdayName(int isoWeekday, String locale) =>
      // 1 January 2024 was a Monday.
      DateFormat('EEEE', locale).format(DateTime.utc(2024, 1, isoWeekday));

  /// A clinic wall-clock time as the API sends it (`09:00`, 24-hour), for reading: "9:00 AM".
  /// Throws [FormatException] for anything else.
  static String clockTime(String hoursMinutes, String locale) {
    final match = _clockTime.firstMatch(hoursMinutes);
    final hours = match == null ? 99 : int.parse(match.group(1)!);
    final minutes = match == null ? 99 : int.parse(match.group(2)!);
    if (hours > 23 || minutes > 59) {
      throw FormatException('Not a time of day', hoursMinutes);
    }
    return DateFormat(
      'h:mm a',
      locale,
    ).format(DateTime.utc(2024, 1, 1, hours, minutes));
  }

  static final RegExp _clockTime = RegExp(r'^(\d{2}):(\d{2})$');

  /// For example "22 Dec 2026".
  static String date(DateTime instant, String locale) =>
      DateFormat('d MMM y', locale).format(wallClock(instant));

  /// For example "Tue, 22 Dec".
  static String weekdayDate(DateTime instant, String locale) =>
      DateFormat('EEE, d MMM', locale).format(wallClock(instant));

  /// For example "4:30 PM".
  static String time(DateTime instant, String locale) =>
      DateFormat('h:mm a', locale).format(wallClock(instant));

  /// For example "22 Dec 2026, 4:30 PM".
  static String dateTime(DateTime instant, String locale) =>
      DateFormat('d MMM y, h:mm a', locale).format(wallClock(instant));
}
