import 'dart:async';

import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/dashboards/dashboard_data.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

// Parts the three first screens share. They show what they are given; which data a screen
// gets, and for whom, is decided by the API and the screen (dashboard_data.dart).

/// A first screen: header, then sections, scrolling as one page.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: CimhansSpacing.pagePadding(context),
    children: children,
  );
}

/// The page's heading, a line under it, and a button that loads the page again.
class DashboardHeader extends StatelessWidget {
  const DashboardHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onRefresh,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: CimhansSpacing.lg),
      // Each text a node of its own: merged into the list item, the line under the heading
      // became the item's own text, which screen readers read before the heading.
      child: Semantics(
        explicitChildNodes: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  // Its own node: merged into the row, the title and the refresh button would
                  // become one landmark on the web instead of the page's heading.
                  Semantics(
                    container: true,
                    header: true,
                    headingLevel: 1,
                    child: Text(title, style: textTheme.headlineMedium),
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: CimhansSpacing.xxs),
                    Text(
                      subtitle!,
                      style: textTheme.bodyLarge?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onRefresh != null)
              IconButton(
                onPressed: onRefresh,
                tooltip: l10n.actionRefresh,
                icon: const Icon(Icons.refresh),
              ),
          ],
        ),
      ),
    );
  }
}

/// A titled part of a first screen.
class DashboardSection extends StatelessWidget {
  const DashboardSection({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;

  /// For example a "Show as table" button, after the title.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final heading = Semantics(
      container: true,
      header: true,
      headingLevel: 2,
      child: Text(title, style: textTheme.titleLarge),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: CimhansSpacing.lg),
      // Each text a node of its own, as in DashboardHeader: merged into the list item, a plain
      // line of the section became the item's own text, read before the heading.
      child: Semantics(
        explicitChildNodes: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (trailing == null)
              heading
            else
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: CimhansSpacing.sm,
                runSpacing: CimhansSpacing.xxs,
                children: <Widget>[heading, trailing!],
              ),
            const SizedBox(height: CimhansSpacing.sm),
            child,
          ],
        ),
      ),
    );
  }
}

/// Sections in two columns where the page is wide enough (`06-ui-spec.md` §5: two columns from
/// 840 dp), one after the other otherwise. Screen readers read [main] first either way.
class DashboardColumns extends StatelessWidget {
  const DashboardColumns({super.key, required this.main, required this.side});

  final List<Widget> main;
  final List<Widget> side;

  /// The narrowest page content, at 100 % text, that gets two columns. It grows with the text
  /// scale, so that large text keeps one readable column.
  static const double minTwoColumnWidth = 720;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final twoColumns =
          side.isNotEmpty &&
          constraints.maxWidth >=
              MediaQuery.textScalerOf(context).scale(minTwoColumnWidth);
      if (!twoColumns) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[...main, ...side],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: main,
            ),
          ),
          const SizedBox(width: CimhansSpacing.lg),
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: side,
            ),
          ),
        ],
      );
    },
  );
}

/// A count with its label ("Registered 12"): read together by screen readers. Counts only:
/// never a percentage, score, rank or comparison (`06-ui-spec.md` §1, PRD §8).
class CountTile extends StatelessWidget {
  const CountTile({super.key, required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: CimhansCard(
        child: Column(
          // In a row of taller tiles the count goes to the bottom, level with the others.
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: CimhansSpacing.xxs),
            Text(
              NumberFormat.decimalPattern(l10n.localeName).format(count),
              style: textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Count tiles in rows, as many to a row as fit. The tiles of a row are as tall as its tallest:
/// a label that wraps makes the whole row taller, so the counts stay level.
class CountTileGrid extends StatelessWidget {
  const CountTileGrid({super.key, required this.tiles});

  final List<CountTile> tiles;

  /// The narrowest a tile gets at 100 % text; it grows with the text scale.
  static const double minTileWidth = 150;

  @override
  Widget build(BuildContext context) {
    if (tiles.isEmpty) {
      return const SizedBox.shrink();
    }
    final minWidth = MediaQuery.textScalerOf(context).scale(minTileWidth);
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = CimhansSpacing.sm;
        final width = constraints.maxWidth;
        final perRow = ((width + gap) / (minWidth + gap)).floor().clamp(
          1,
          tiles.length,
        );
        final tileWidth = (width - gap * (perRow - 1)) / perRow;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (var first = 0; first < tiles.length; first += perRow) ...[
              if (first > 0) const SizedBox(height: gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final (index, tile)
                        in tiles.skip(first).take(perRow).indexed) ...[
                      if (index > 0) const SizedBox(width: gap),
                      SizedBox(width: tileWidth, child: tile),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Rows in one card, separated by lines. Rows are not cards themselves.
class ItemListCard extends StatelessWidget {
  const ItemListCard({super.key, required this.items});

  final List<Widget> items;

  @override
  Widget build(BuildContext context) => CimhansCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final (index, item) in items.indexed) ...<Widget>[
          if (index > 0) const Divider(height: 1),
          item,
        ],
      ],
    ),
  );
}

/// One row of an [ItemListCard]: a title, lines under it, and an optional status.
class ItemRow extends StatelessWidget {
  const ItemRow({
    super.key,
    required this.title,
    this.lines = const <String>[],
    this.status,
    this.body,
  });

  final String title;
  final List<String> lines;
  final StatusChip? status;

  /// Longer text after the lines, for example feedback or an announcement.
  final String? body;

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
            Text(title, style: textTheme.titleMedium),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: CimhansSpacing.xxs),
                child: Text(
                  line,
                  style: textTheme.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
              ),
            if (body != null)
              Padding(
                padding: const EdgeInsets.only(top: CimhansSpacing.xs),
                child: Text(body!, style: textTheme.bodyLarge),
              ),
            if (status != null)
              Padding(
                padding: const EdgeInsets.only(top: CimhansSpacing.xs),
                child: status,
              ),
          ],
        ),
      ),
    );
  }
}

/// What a section will show once there is something: one sentence (`06-ui-spec.md` §7).
class SectionNote extends StatelessWidget {
  const SectionNote({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => CimhansCard(
    child: Text(
      message,
      style: Theme.of(context).textTheme.bodyLarge
          ?.copyWith(color: CimhansPalette.of(context).textSecondary),
    ),
  );
}

/// A failed request: the problem, "Try again" and the reference for support.
class DashboardError extends StatelessWidget {
  const DashboardError({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final problem = problemOf(error);
    return ErrorState(
      title: problemMessage(AppLocalizations.of(context), problem),
      requestId: problem.requestId,
      onRetry: onRetry,
    );
  }
}

/// When a request of [provider] fails because the session changed (the sign-in ended, the
/// account was deactivated, a step is due), asks for the session again: the router then leaves
/// the screen. Call from `build`; it also starts the request, if it has not started yet.
///
/// Only a finished failure counts: a request loading again still carries the previous error.
void recheckSessionOnFailure<T>(
  WidgetRef ref,
  ProviderListenable<AsyncValue<T>> provider,
) {
  ref.listen<AsyncValue<T>>(provider, (previous, next) {
    if (next case AsyncError(:final ApiProblem error)) {
      unawaited(ref.read(sessionProvider.notifier).recheckAfter(error));
    }
  });
}

/// Starts loading the announcements together with the page's own data (not after it), and
/// rechecks the session if they fail. Call from the `build` of a page that shows
/// [AnnouncementsSection].
void loadAnnouncements(WidgetRef ref) =>
    recheckSessionOnFailure(ref, announcementsProvider);

/// "Hello, Sample Parent", or "Hello" for an account without a name.
String greetingFor(AppLocalizations l10n, Session session) {
  final name = session is SignedIn ? session.fullName.trim() : '';
  return name.isEmpty
      ? l10n.dashboardGreetingNoName
      : l10n.dashboardGreeting(name: name);
}

/// "Wed, 23 Dec, 3:00 PM – 4:00 PM", in clinic time.
String appointmentSlot(
  AppLocalizations l10n,
  DateTime startsAt,
  DateTime endsAt,
) => l10n.dashboardDayTimeRange(
  day: ClinicTime.weekdayDate(startsAt, l10n.localeName),
  start: ClinicTime.time(startsAt, l10n.localeName),
  end: ClinicTime.time(endsAt, l10n.localeName),
);

/// "3:00 PM – 4:00 PM", in clinic time.
String appointmentTimes(
  AppLocalizations l10n,
  DateTime startsAt,
  DateTime endsAt,
) => l10n.dashboardTimeRange(
  start: ClinicTime.time(startsAt, l10n.localeName),
  end: ClinicTime.time(endsAt, l10n.localeName),
);

StatusChip appointmentStatusChip(
  AppLocalizations l10n,
  api.AppointmentStatus status,
) => switch (status) {
  api.AppointmentStatus.pending => StatusChip(
    label: l10n.appointmentStatusPending,
    tone: StatusTone.warning,
  ),
  api.AppointmentStatus.confirmed => StatusChip(
    label: l10n.appointmentStatusConfirmed,
    tone: StatusTone.success,
  ),
  api.AppointmentStatus.checkedIn => StatusChip(
    label: l10n.appointmentStatusCheckedIn,
    tone: StatusTone.info,
  ),
  api.AppointmentStatus.inProgress => StatusChip(
    label: l10n.appointmentStatusInProgress,
    tone: StatusTone.info,
  ),
  api.AppointmentStatus.completed => StatusChip(
    label: l10n.appointmentStatusCompleted,
    tone: StatusTone.success,
  ),
  api.AppointmentStatus.rescheduled => StatusChip(
    label: l10n.appointmentStatusRescheduled,
    tone: StatusTone.neutral,
  ),
  api.AppointmentStatus.cancelled => StatusChip(
    label: l10n.appointmentStatusCancelled,
    tone: StatusTone.neutral,
  ),
  api.AppointmentStatus.noShow => StatusChip(
    label: l10n.appointmentStatusNoShow,
    tone: StatusTone.neutral,
  ),
};

String consultationModeLabel(
  AppLocalizations l10n,
  api.ConsultationMode mode,
) => switch (mode) {
  api.ConsultationMode.inPerson => l10n.consultationModeInPerson,
  api.ConsultationMode.online => l10n.consultationModeOnline,
};

/// The activity status chips of `06-ui-spec.md` §6.2, with the gentle wording for "overdue".
StatusChip occurrenceStatusChip(
  AppLocalizations l10n,
  api.OccurrenceStatus status,
) => switch (status) {
  api.OccurrenceStatus.assigned => StatusChip(
    label: l10n.statusAssigned,
    tone: StatusTone.neutral,
  ),
  api.OccurrenceStatus.submitted => StatusChip(
    label: l10n.statusSubmitted,
    tone: StatusTone.info,
  ),
  api.OccurrenceStatus.reviewed => StatusChip(
    label: l10n.statusReviewed,
    tone: StatusTone.success,
  ),
  api.OccurrenceStatus.needsRevision => StatusChip(
    label: l10n.statusNeedsRevision,
    tone: StatusTone.warning,
  ),
  api.OccurrenceStatus.completed => StatusChip(
    label: l10n.statusCompleted,
    tone: StatusTone.success,
  ),
  api.OccurrenceStatus.overdue => StatusChip(
    label: l10n.statusOverdue,
    tone: StatusTone.warning,
  ),
  api.OccurrenceStatus.cancelled => StatusChip(
    label: l10n.statusCancelled,
    tone: StatusTone.neutral,
  ),
};

/// The clinic's current announcements for the user's audience and branch (newest first).
/// A failure here leaves the rest of the screen usable. The page starts the request
/// ([loadAnnouncements]).
class AnnouncementsSection extends ConsumerWidget {
  const AnnouncementsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final announcements = ref.watch(announcementsProvider);
    return DashboardSection(
      title: l10n.announcementsHeading,
      child: announcements.when(
        data: (page) => page.items.isEmpty
            ? SectionNote(message: l10n.announcementsNone)
            : ItemListCard(
                items: <Widget>[
                  for (final announcement in page.items)
                    ItemRow(
                      title: announcement.title,
                      lines: <String>[
                        l10n.announcementPublished(
                          date: ClinicTime.date(
                            announcement.publishedAt,
                            l10n.localeName,
                          ),
                        ),
                      ],
                      body: announcement.body,
                    ),
                ],
              ),
        error: (error, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SectionNote(message: l10n.announcementsUnavailable),
            const SizedBox(height: CimhansSpacing.xs),
            OutlinedButton(
              onPressed: () => ref.invalidate(announcementsProvider),
              child: Text(l10n.actionRetry),
            ),
          ],
        ),
        loading: () => const LoadingSkeleton(),
      ),
    );
  }
}
