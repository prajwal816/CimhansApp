import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/dashboards/dashboard_components.dart';
import 'package:cimhans_care/features/dashboards/dashboard_data.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Support (PAR-14, `06-ui-spec.md` §6.5, criterion D5): the notice that messaging is not an
/// emergency service, the urgent-help numbers, and the clinic's address, phone, email, website
/// and opening hours.
///
/// Everything comes from the clinic's settings through `GET /clinic`; the app adds no number,
/// promise or advice of its own. While CIMHANS has not confirmed the details (decisions D12 and
/// D15) the screen says so next to them.
class SupportPage extends ConsumerWidget {
  const SupportPage({super.key});

  /// Readable line length.
  static const double maxWidth = 720;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    recheckSessionOnFailure(ref, clinicInformationProvider);
    final clinic = ref.watch(clinicInformationProvider);
    return DashboardPage(
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.topStart,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                DashboardHeader(
                  title: l10n.navSupport,
                  onRefresh: () => ref.invalidate(clinicInformationProvider),
                ),
                ...clinic.when(
                  data: (value) => _content(l10n, value),
                  error: (error, _) => <Widget>[
                    // The emergency notice stays on screen even without the clinic's data.
                    NoticeBanner(
                      message: l10n.supportUnavailable,
                      tone: StatusTone.warning,
                    ),
                    const SizedBox(height: CimhansSpacing.md),
                    DashboardError(
                      error: error,
                      onRetry: () => ref.invalidate(clinicInformationProvider),
                    ),
                  ],
                  loading: () => const <Widget>[LoadingSkeleton(lines: 6)],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _content(AppLocalizations l10n, api.ClinicDto clinic) {
    final support = clinic.support;
    return <Widget>[
      NoticeBanner(message: support.messagingNotice, tone: StatusTone.warning),
      const SizedBox(height: CimhansSpacing.lg),
      DashboardSection(
        title: l10n.supportUrgentHeading,
        trailing: support.confirmed ? null : const _NotConfirmed(),
        child: support.urgentHelp.isEmpty
            ? SectionNote(message: l10n.supportUrgentNone)
            : ItemListCard(
                items: <Widget>[
                  for (final number in support.urgentHelp)
                    _ContactRow(label: number.label, value: number.phone),
                ],
              ),
      ),
      if (clinic.branches.isEmpty)
        DashboardSection(
          title: clinic.name ?? l10n.supportClinicHeading,
          child: SectionNote(message: l10n.supportNoBranch),
        )
      else
        for (final branch in clinic.branches)
          DashboardSection(
            title: clinic.branches.length == 1
                ? clinic.name ?? l10n.supportClinicHeading
                : branch.name,
            trailing: clinic.detailsConfirmed ? null : const _NotConfirmed(),
            child: _BranchDetails(clinic: clinic, branch: branch),
          ),
    ];
  }
}

class _NotConfirmed extends StatelessWidget {
  const _NotConfirmed();

  @override
  Widget build(BuildContext context) => StatusChip(
    label: AppLocalizations.of(context).dashboardNotConfirmed,
    tone: StatusTone.warning,
    icon: Icons.info_outline,
  );
}

/// A label and a value, such as a phone number, read together. The value is plain text: a
/// SelectableText would turn the row into a text field, which the web exposes to screen readers
/// without its value, so the number would not be read.
class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(CimhansSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: CimhansSpacing.xxs),
            Text(value, style: textTheme.titleLarge),
          ],
        ),
      ),
    );
  }
}

class _BranchDetails extends StatelessWidget {
  const _BranchDetails({required this.clinic, required this.branch});

  final api.ClinicDto clinic;
  final api.ClinicBranchDto branch;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final place = <String>[?branch.city, ?branch.state].join(', ');
    final address = <String>[
      ...branch.addressLines,
      if (place.isNotEmpty || branch.postalCode != null)
        <String>[if (place.isNotEmpty) place, ?branch.postalCode].join(' '),
    ];
    return ItemListCard(
      items: <Widget>[
        if (address.isNotEmpty)
          _Field(label: l10n.supportAddress, value: address.join('\n')),
        if (branch.phoneE164 case final phone?)
          _Field(label: l10n.supportPhone, value: phoneForReading(phone)),
        if (branch.email case final email?)
          _Field(label: l10n.supportEmail, value: email),
        if (clinic.website case final website?)
          _Field(label: l10n.supportWebsite, value: website),
        _OpeningHours(hours: branch.hours, timezone: branch.timezone),
        if (clinic.consultationModes.isNotEmpty)
          _Field(
            label: l10n.supportConsultations,
            value: <String>[
              for (final mode in clinic.consultationModes)
                consultationModeLabel(l10n, mode),
            ].join(', '),
          ),
        if (clinic.languages.isNotEmpty)
          _Field(
            label: l10n.supportLanguages,
            value: <String>[
              for (final language in clinic.languages)
                languageName(l10n, language),
            ].join(', '),
          ),
      ],
    );
  }
}

/// A detail of the branch and its label, read together; plain text for the reason given at
/// [_ContactRow].
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(CimhansSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: CimhansSpacing.xxs),
            Text(value, style: textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}

/// Monday to Sunday, each with its hours or "Closed" (no hours set for that day).
class _OpeningHours extends StatelessWidget {
  const _OpeningHours({required this.hours, required this.timezone});

  final List<api.OpeningHoursDto> hours;

  /// The branch's time zone (IANA); the clinic's is Asia/Kolkata.
  final String timezone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    String hoursOf(int weekday) {
      final day = hours.where((entry) => entry.weekday == weekday);
      if (day.isEmpty) {
        return l10n.supportClosed;
      }
      try {
        return l10n.dashboardTimeRange(
          start: ClinicTime.clockTime(day.first.opensAt, l10n.localeName),
          end: ClinicTime.clockTime(day.first.closesAt, l10n.localeName),
        );
      } on FormatException {
        return l10n.dashboardTimeRange(
          start: day.first.opensAt,
          end: day.first.closesAt,
        );
      }
    }

    return Padding(
      padding: const EdgeInsets.all(CimhansSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l10n.supportHours,
            style: textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: CimhansSpacing.xxs),
          for (
            var weekday = DateTime.monday;
            weekday <= DateTime.sunday;
            weekday++
          )
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: CimhansSpacing.xxs,
                ),
                child: Wrap(
                  spacing: CimhansSpacing.sm,
                  children: <Widget>[
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 120),
                      child: Text(
                        ClinicTime.weekdayName(weekday, l10n.localeName),
                        style: textTheme.bodyLarge,
                      ),
                    ),
                    Text(hoursOf(weekday), style: textTheme.bodyLarge),
                  ],
                ),
              ),
            ),
          const SizedBox(height: CimhansSpacing.xxs),
          Text(
            timezone == 'Asia/Kolkata' ? l10n.supportTimezone : timezone,
            style: textTheme.bodyMedium?.copyWith(color: palette.textSecondary),
          ),
        ],
      ),
    );
  }
}

String languageName(AppLocalizations l10n, api.Language language) =>
    switch (language) {
      api.Language.en => l10n.languageEnglish,
      api.Language.te => l10n.languageTelugu,
      api.Language.hi => l10n.languageHindi,
    };

/// An E.164 number spaced for reading: Indian numbers as "+91 95156 90010", others unchanged.
String phoneForReading(String e164) {
  final indian = RegExp(r'^\+91(\d{5})(\d{5})$').firstMatch(e164);
  return indian == null ? e164 : '+91 ${indian.group(1)} ${indian.group(2)}';
}
