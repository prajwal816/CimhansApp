import 'dart:math' as math;

import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/dashboards/dashboard_components.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The admin overview's weekly appointment chart (`06-ui-spec.md` §6.4, criterion D4): every day
/// the server sends (Monday to Sunday, so the bars add up to the week's count; never only the
/// days the opening hours list), confirmed and cancelled side by side, every value written on
/// its bar, and a table with the same numbers ("Show as table").
///
/// Colour: the brand is monochrome, so the chart is too. Confirmed bars are in the text colour
/// and cancelled bars in the outline grey: in light mode #171717 and #737373 on #FFFFFF, in dark
/// mode #F5F5F5 and #737373 on #171717. Both pass 3:1 against the card (17.9 and 4.7 : 1 light;
/// 16.4 and 3.8 : 1 dark) and differ by ΔE 35 (light) and 41 (dark) in OKLab, also under colour
/// blindness. Identity never rests on colour alone: the legend, the fixed order (confirmed left),
/// the number on every bar, the tooltip, the screen-reader label of each day and the table.
class WeeklyAppointmentsSection extends StatefulWidget {
  const WeeklyAppointmentsSection({super.key, required this.days});

  final List<api.AppointmentDayDto> days;

  @override
  State<WeeklyAppointmentsSection> createState() =>
      _WeeklyAppointmentsSectionState();
}

class _WeeklyAppointmentsSectionState extends State<WeeklyAppointmentsSection> {
  bool _asTable = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final days = <_Day>[
      for (final day in widget.days) _Day.of(day, l10n.localeName),
    ];
    final empty = days.every((day) => day.confirmed == 0 && day.cancelled == 0);
    return DashboardSection(
      title: l10n.chartWeekTitle,
      trailing: empty
          ? null
          : TextButton(
              onPressed: () => setState(() => _asTable = !_asTable),
              child: Text(_asTable ? l10n.chartShowChart : l10n.chartShowTable),
            ),
      child: empty
          ? SectionNote(message: l10n.chartNoAppointments)
          : CimhansCard(
              child: _asTable ? _WeekTable(days: days) : _WeekChart(days: days),
            ),
    );
  }
}

/// One day of the chart, with its labels in the user's language.
final class _Day {
  const _Day({
    required this.date,
    required this.weekday,
    required this.dayOfMonth,
    required this.fullName,
    required this.confirmed,
    required this.cancelled,
  });

  factory _Day.of(api.AppointmentDayDto day, String locale) {
    try {
      final date = ClinicTime.calendarDate(day.date);
      return _Day(
        date: date,
        weekday: ClinicTime.shortWeekday(date, locale),
        dayOfMonth: ClinicTime.dayOfMonth(date, locale),
        fullName: ClinicTime.fullDay(date, locale),
        confirmed: day.confirmed,
        cancelled: day.cancelled,
      );
    } on FormatException {
      // Not a date: show what the API sent rather than nothing.
      return _Day(
        date: null,
        weekday: day.date,
        dayOfMonth: '',
        fullName: day.date,
        confirmed: day.confirmed,
        cancelled: day.cancelled,
      );
    }
  }

  /// The clinic date; null when the API sent something else.
  final DateTime? date;

  /// "Mon", under the bars.
  final String weekday;

  /// "21", under the weekday: the month is in the week's range above the chart.
  final String dayOfMonth;

  /// "Monday 21 December", for the tooltip, the screen reader and the table.
  final String fullName;
  final int confirmed;
  final int cancelled;
}

String _count(BuildContext context, int value) =>
    NumberFormat.decimalPattern(AppLocalizations.of(context).localeName)
        .format(value);

class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.days});

  final List<_Day> days;

  /// Height of the tallest bar.
  static const double plotHeight = 120;

  /// Widest a bar gets (thin marks: the rest of the day's slot stays empty).
  static const double maxBarWidth = 24;

  /// Surface gap between the two bars of a day.
  static const double barGap = 2;

  /// Space on each side of a day's pair of bars.
  static const double dayPadding = 4;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final valueStyle = textTheme.labelMedium?.copyWith(
      color: palette.textPrimary,
    );
    // Room above the tallest bar for its value, at the current text scale.
    final painter = TextPainter(
      text: TextSpan(text: '0', style: valueStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final valueHeight = painter.height;
    painter.dispose();
    final largest = days.fold<int>(
      1,
      (most, day) => math.max(most, math.max(day.confirmed, day.cancelled)),
    );
    // The week once, "21 Dec – 27 Dec", so each day needs only its number.
    final first = days.first.date;
    final last = days.last.date;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (first != null && last != null) ...<Widget>[
          Text(
            l10n.dashboardDateRange(
              start: ClinicTime.dayMonth(first, l10n.localeName),
              end: ClinicTime.dayMonth(last, l10n.localeName),
            ),
            style: textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: CimhansSpacing.sm),
        ],
        Wrap(
          spacing: CimhansSpacing.md,
          runSpacing: CimhansSpacing.xxs,
          children: <Widget>[
            _LegendEntry(
              color: palette.textPrimary,
              label: l10n.chartConfirmed,
            ),
            _LegendEntry(color: palette.outline, label: l10n.chartCancelled),
          ],
        ),
        const SizedBox(height: CimhansSpacing.md),
        LayoutBuilder(
          builder: (context, constraints) {
            final dayWidth = constraints.maxWidth / days.length;
            final barWidth = ((dayWidth - barGap - 2 * dayPadding) / 2).clamp(
              4.0,
              maxBarWidth,
            );
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final day in days)
                  SizedBox(
                    width: dayWidth,
                    child: _DayBars(
                      day: day,
                      largest: largest,
                      barWidth: barWidth,
                      valueStyle: valueStyle,
                      plotHeight: plotHeight + valueHeight + barGap,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _DayBars extends StatelessWidget {
  const _DayBars({
    required this.day,
    required this.largest,
    required this.barWidth,
    required this.valueStyle,
    required this.plotHeight,
  });

  final _Day day;
  final int largest;
  final double barWidth;
  final TextStyle? valueStyle;

  /// Bars and their value labels together.
  final double plotHeight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final summary = l10n.chartDaySummary(
      day: day.fullName,
      confirmed: day.confirmed,
      cancelled: day.cancelled,
    );
    return Semantics(
      container: true,
      label: summary,
      child: ExcludeSemantics(
        child: Tooltip(
          message: summary,
          excludeFromSemantics: true,
          child: Column(
            children: <Widget>[
              SizedBox(
                height: plotHeight,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    _Bar(
                      value: day.confirmed,
                      largest: largest,
                      width: barWidth,
                      color: palette.textPrimary,
                      valueStyle: valueStyle,
                    ),
                    const SizedBox(width: _WeekChart.barGap),
                    _Bar(
                      value: day.cancelled,
                      largest: largest,
                      width: barWidth,
                      color: palette.outline,
                      valueStyle: valueStyle,
                    ),
                  ],
                ),
              ),
              // The baseline: a hairline, one step off the surface.
              Container(height: 1, color: palette.divider),
              const SizedBox(height: CimhansSpacing.xxs),
              _AxisLabel(text: day.weekday, style: textTheme.labelLarge),
              if (day.dayOfMonth.isNotEmpty)
                _AxisLabel(
                  text: day.dayOfMonth,
                  style: textTheme.labelMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A label under a day's bars: shrinks to fit its slot rather than overflow, and keeps clear of
/// the neighbouring day's label.
class _AxisLabel extends StatelessWidget {
  const _AxisLabel({required this.text, required this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: _WeekChart.barGap),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style),
    ),
  );
}

/// One bar: grows from the baseline, rounded only at its end, with its value on the cap. A zero
/// draws no bar, only its "0".
class _Bar extends StatelessWidget {
  const _Bar({
    required this.value,
    required this.largest,
    required this.width,
    required this.color,
    required this.valueStyle,
  });

  final int value;
  final int largest;
  final double width;
  final Color color;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.end,
    children: <Widget>[
      SizedBox(
        // The label may use half of the gap on each side, never more.
        width: width + _WeekChart.barGap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(_count(context, value), style: valueStyle),
        ),
      ),
      const SizedBox(height: _WeekChart.barGap),
      Container(
        width: width,
        height: _WeekChart.plotHeight * value / largest,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
        ),
      ),
    ],
  );
}

class _LegendEntry extends StatelessWidget {
  const _LegendEntry({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      ExcludeSemantics(
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.all(Radius.circular(2)),
          ),
        ),
      ),
      const SizedBox(width: CimhansSpacing.xs),
      Flexible(
        child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ),
    ],
  );
}

/// The chart's numbers as a table: the alternative for screen readers, keyboards and print.
class _WeekTable extends StatelessWidget {
  const _WeekTable({required this.days});

  final List<_Day> days;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final palette = CimhansPalette.of(context);
    Widget cell(String text, {bool header = false, bool number = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: CimhansSpacing.xs),
          child: Text(
            text,
            textAlign: number ? TextAlign.end : TextAlign.start,
            style: header
                ? textTheme.labelLarge?.copyWith(color: palette.textSecondary)
                : textTheme.bodyLarge?.copyWith(
                    fontFeatures: number
                        ? const <FontFeature>[FontFeature.tabularFigures()]
                        : null,
                  ),
          ),
        );
    return Table(
      columnWidths: const <int, TableColumnWidth>{
        0: FlexColumnWidth(2),
        1: FlexColumnWidth(),
        2: FlexColumnWidth(),
      },
      border: TableBorder(horizontalInside: BorderSide(color: palette.divider)),
      children: <TableRow>[
        TableRow(
          children: <Widget>[
            cell(l10n.chartDay, header: true),
            cell(l10n.chartConfirmed, header: true, number: true),
            cell(l10n.chartCancelled, header: true, number: true),
          ],
        ),
        for (final day in days)
          TableRow(
            children: <Widget>[
              cell(day.fullName),
              cell(_count(context, day.confirmed), number: true),
              cell(_count(context, day.cancelled), number: true),
            ],
          ),
      ],
    );
  }
}
