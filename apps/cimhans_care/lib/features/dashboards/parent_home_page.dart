import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/dashboards/dashboard_components.dart';
import 'package:cimhans_care/features/dashboards/dashboard_data.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The parent's Home (PAR-01, PAR-02, `06-ui-spec.md` §6.1): for one verified child at a time,
/// the next appointment, activities due today, this week's activity counts, recent feedback
/// and the care team; the clinic's announcements; the way to urgent help.
///
/// Only the child the API returned is shown; choosing another child loads that child's summary
/// and shows nothing of the previous one meanwhile. Children whose link the clinic has not
/// verified appear by name only. Booking (M05) and submitting activities (M06) come with their
/// milestones; until then there is no button for them.
class ParentHomePage extends ConsumerWidget {
  const ParentHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(sessionProvider);
    recheckSessionOnFailure(ref, parentDashboardProvider);
    loadAnnouncements(ref);
    // The chosen child is no longer linked (or never was): back to the first verified child.
    ref.listen(parentDashboardProvider, (previous, next) {
      if (next case AsyncError(error: ApiProblem(code: 'not_found'))
          when ref.read(selectedChildProvider) != null) {
        ref.read(selectedChildProvider.notifier).clear();
      }
    });
    final dashboard = ref.watch(parentDashboardProvider);
    return DashboardPage(
      children: <Widget>[
        DashboardHeader(
          title: greetingFor(l10n, session),
          onRefresh: () {
            ref
              ..invalidate(parentDashboardProvider)
              ..invalidate(announcementsProvider);
          },
        ),
        ...dashboard.when(
          data: (value) => _content(context, ref, value),
          error: (error, _) => <Widget>[
            DashboardError(
              error: error,
              onRetry: () => ref.invalidate(parentDashboardProvider),
            ),
          ],
          loading: () => const <Widget>[LoadingSkeleton(lines: 6)],
        ),
        const _UrgentHelpLink(),
      ],
    );
  }

  List<Widget> _content(
    BuildContext context,
    WidgetRef ref,
    api.ParentDashboardDto dashboard,
  ) {
    final l10n = AppLocalizations.of(context);
    final verified = <api.LinkedChildDto>[
      for (final child in dashboard.children)
        if (child.linkStatus == api.GuardianLinkState.verified) child,
    ];
    final pending = <api.LinkedChildDto>[
      for (final child in dashboard.children)
        if (child.linkStatus == api.GuardianLinkState.pending) child,
    ];
    final pendingNotices = <Widget>[
      for (final child in pending)
        Padding(
          padding: const EdgeInsets.only(bottom: CimhansSpacing.md),
          child: NoticeBanner(
            message: l10n.parentChildPending(name: child.displayName),
            tone: StatusTone.info,
          ),
        ),
    ];
    final selected = dashboard.selected;
    if (selected == null) {
      return <Widget>[
        ...pendingNotices,
        EmptyState(
          message: l10n.parentNoVerifiedChild,
          icon: Icons.family_restroom_outlined,
          actionLabel: l10n.childrenTitle,
          onAction: () => context.go(AppPaths.parentChildren),
        ),
      ];
    }
    return <Widget>[
      _ChildChoice(children: verified, selectedId: selected.patientId),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.only(bottom: CimhansSpacing.md),
          child: TextButton.icon(
            onPressed: () => context.go(AppPaths.parentChildren),
            icon: const Icon(Icons.family_restroom_outlined),
            label: Text(l10n.childrenTitle),
          ),
        ),
      ),
      ...pendingNotices,
      DashboardColumns(
        main: <Widget>[
          _NextAppointment(appointment: selected.nextAppointment),
          _DueToday(activities: selected.dueToday),
          _ActivityCounts(counts: selected.activities),
          _RecentFeedback(feedback: selected.recentFeedback),
        ],
        side: <Widget>[
          _CareTeam(members: selected.careTeam),
          const AnnouncementsSection(),
        ],
      ),
    ];
  }
}

/// Whose information the page shows. With several verified children, the choice between them
/// (one at a time, never side by side).
class _ChildChoice extends ConsumerWidget {
  const _ChildChoice({required this.children, required this.selectedId});

  final List<api.LinkedChildDto> children;
  final String selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    if (children.length < 2) {
      final current = children.where((child) => child.patientId == selectedId);
      return current.isEmpty
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(bottom: CimhansSpacing.md),
              child: Semantics(
                container: true,
                header: true,
                headingLevel: 2,
                child: Text(
                  current.first.displayName,
                  style: textTheme.titleLarge,
                ),
              ),
            );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: CimhansSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.parentChildChoice, style: textTheme.labelLarge),
          const SizedBox(height: CimhansSpacing.xs),
          Wrap(
            spacing: CimhansSpacing.xs,
            runSpacing: CimhansSpacing.xs,
            children: <Widget>[
              for (final child in children)
                ChoiceChip(
                  label: Text(child.displayName),
                  selected: child.patientId == selectedId,
                  onSelected: (_) => ref
                      .read(selectedChildProvider.notifier)
                      .select(child.patientId),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NextAppointment extends StatelessWidget {
  const _NextAppointment({required this.appointment});

  final api.ChildSummaryDtoNextAppointment? appointment;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final next = appointment;
    return DashboardSection(
      title: l10n.parentNextAppointmentHeading,
      child: next == null
          ? SectionNote(message: l10n.parentNextAppointmentNone)
          : ItemListCard(
              items: <Widget>[
                ItemRow(
                  title: appointmentSlot(l10n, next.startsAt, next.endsAt),
                  lines: <String>[
                    l10n.parentAppointmentWith(
                      service: next.serviceName,
                      therapist: next.therapistName,
                    ),
                    consultationModeLabel(l10n, next.mode),
                  ],
                  status: appointmentStatusChip(l10n, next.status),
                ),
              ],
            ),
    );
  }
}

class _DueToday extends StatelessWidget {
  const _DueToday({required this.activities});

  final List<api.DueActivityDto> activities;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DashboardSection(
      title: l10n.parentDueTodayHeading,
      child: activities.isEmpty
          ? SectionNote(message: l10n.parentDueTodayNone)
          : ItemListCard(
              items: <Widget>[
                for (final activity in activities)
                  ItemRow(
                    title: activity.title,
                    lines: <String>[
                      l10n.parentDueAt(
                        time: ClinicTime.time(activity.dueAt, l10n.localeName),
                      ),
                    ],
                    status: occurrenceStatusChip(l10n, activity.status),
                  ),
              ],
            ),
    );
  }
}

/// This week's activities in three counts. Counts of activities, never a percentage, a score
/// or a judgement (`06-ui-spec.md` §1 and §6.1).
class _ActivityCounts extends StatelessWidget {
  const _ActivityCounts({required this.counts});

  final api.ActivityCountsDto counts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final week = weekRange(l10n, counts.weekStart, counts.weekEnd);
    return DashboardSection(
      title: l10n.parentActivitiesHeading,
      child: CimhansCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (week != null) ...<Widget>[
              Text(
                week,
                style: textTheme.bodyMedium?.copyWith(
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: CimhansSpacing.xs),
            ],
            Text(
              l10n.parentActivitiesToDo(count: counts.toDo),
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: CimhansSpacing.xxs),
            Text(
              l10n.parentActivitiesWaiting(count: counts.awaitingFeedback),
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: CimhansSpacing.xxs),
            Text(
              l10n.parentActivitiesDone(count: counts.done),
              style: textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// "21 Dec – 27 Dec" for two clinic dates; null when the API sent something else.
String? weekRange(AppLocalizations l10n, String start, String end) {
  try {
    return l10n.dashboardDateRange(
      start: ClinicTime.dayMonth(
        ClinicTime.calendarDate(start),
        l10n.localeName,
      ),
      end: ClinicTime.dayMonth(ClinicTime.calendarDate(end), l10n.localeName),
    );
  } on FormatException {
    return null;
  }
}

String feedbackKindLabel(AppLocalizations l10n, api.FeedbackKind kind) =>
    switch (kind) {
      api.FeedbackKind.acknowledgement => l10n.feedbackKindAcknowledgement,
      api.FeedbackKind.revisionRequest => l10n.feedbackKindRevisionRequest,
      api.FeedbackKind.clarificationRequest =>
        l10n.feedbackKindClarificationRequest,
      api.FeedbackKind.comment => l10n.feedbackKindComment,
    };

class _RecentFeedback extends StatelessWidget {
  const _RecentFeedback({required this.feedback});

  final List<api.ActivityFeedbackDto> feedback;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DashboardSection(
      title: l10n.parentFeedbackHeading,
      child: feedback.isEmpty
          ? SectionNote(message: l10n.parentFeedbackNone)
          : ItemListCard(
              items: <Widget>[
                for (final item in feedback)
                  ItemRow(
                    title: item.activityTitle,
                    lines: <String>[
                      l10n.parentFeedbackByline(
                        kind: feedbackKindLabel(l10n, item.kind),
                        author: item.authorName,
                        date: ClinicTime.date(item.createdAt, l10n.localeName),
                      ),
                    ],
                    body: item.body,
                  ),
              ],
            ),
    );
  }
}

class _CareTeam extends StatelessWidget {
  const _CareTeam({required this.members});

  final List<api.CareTeamMemberDto> members;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DashboardSection(
      title: l10n.parentCareTeamHeading,
      child: members.isEmpty
          ? SectionNote(message: l10n.parentCareTeamNone)
          : ItemListCard(
              items: <Widget>[
                for (final member in members)
                  ItemRow(
                    title: member.name,
                    lines: <String>[
                      if (member.serviceName case final service?)
                        l10n.parentCareTeamRole(
                          designation: member.designation,
                          service: service,
                        )
                      else
                        member.designation,
                    ],
                  ),
              ],
            ),
    );
  }
}

/// The footer link of `06-ui-spec.md` §6.1, always there, whatever the data.
class _UrgentHelpLink extends StatelessWidget {
  const _UrgentHelpLink();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: CimhansSpacing.md),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton.icon(
        onPressed: () => context.go(AppPaths.parentSupport),
        icon: const Icon(Icons.support_outlined),
        label: Text(AppLocalizations.of(context).parentUrgentHelp),
      ),
    ),
  );
}
