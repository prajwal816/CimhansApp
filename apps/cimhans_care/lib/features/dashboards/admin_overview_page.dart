import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/core/time/clock.dart';
import 'package:cimhans_care/features/dashboards/dashboard_components.dart';
import 'package:cimhans_care/features/dashboards/dashboard_data.dart';
import 'package:cimhans_care/features/dashboards/weekly_appointments_chart.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// The admin's clinic overview (ADM-01, `06-ui-spec.md` §6.4): counts and the weekly appointment
/// chart, then the queues that need someone.
///
/// Each section appears only for roles with its permission, and the API sends only those: a
/// front-desk account sees appointments and its queues, a super admin the privacy requests and
/// escalations, and so on. Counts only: no patient names and no clinical information, and no
/// performance or financial figures. The queues' screens come with M04 and M07; until then the
/// counts only inform.
class AdminOverviewPage extends ConsumerWidget {
  const AdminOverviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final today = ClinicTime.day(ref.watch(clockProvider)());
    recheckSessionOnFailure(ref, adminDashboardProvider);
    loadAnnouncements(ref);
    final dashboard = ref.watch(adminDashboardProvider);
    return DashboardPage(
      children: <Widget>[
        DashboardHeader(
          title: l10n.adminOverviewTitle,
          subtitle: ClinicTime.fullDay(today, l10n.localeName),
          onRefresh: () {
            ref
              ..invalidate(adminDashboardProvider)
              ..invalidate(announcementsProvider);
          },
        ),
        ...dashboard.when(
          data: (value) => _content(l10n, value),
          error: (error, _) => <Widget>[
            DashboardError(
              error: error,
              onRetry: () => ref.invalidate(adminDashboardProvider),
            ),
          ],
          loading: () => const <Widget>[LoadingSkeleton(lines: 6)],
        ),
      ],
    );
  }

  List<Widget> _content(
    AppLocalizations l10n,
    api.AdminDashboardDto dashboard,
  ) {
    final main = <Widget>[
      if (dashboard.patients case final patients?)
        DashboardSection(
          title: l10n.adminPatientsHeading,
          child: CountTileGrid(
            tiles: <CountTile>[
              CountTile(
                label: l10n.adminPatientsRegistered,
                count: patients.registered,
              ),
              CountTile(
                label: l10n.adminPatientsActive,
                count: patients.active,
              ),
              CountTile(
                label: l10n.adminPatientsProspective,
                count: patients.prospective,
              ),
            ],
          ),
        ),
      if (dashboard.appointments case final appointments?) ...<Widget>[
        DashboardSection(
          title: l10n.adminAppointmentsHeading,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              CountTileGrid(
                tiles: <CountTile>[
                  CountTile(
                    label: l10n.adminAppointmentsToday,
                    count: appointments.today.scheduled,
                  ),
                  CountTile(
                    label: l10n.adminAppointmentsWeek,
                    count: appointments.thisWeek,
                  ),
                ],
              ),
              const SizedBox(height: CimhansSpacing.sm),
              _TodayOutcomes(today: appointments.today),
            ],
          ),
        ),
        WeeklyAppointmentsSection(days: appointments.week),
      ],
      if (dashboard.employees case final employees?)
        DashboardSection(
          title: l10n.adminEmployeesHeading,
          child: CountTileGrid(
            tiles: <CountTile>[
              CountTile(
                label: l10n.adminEmployeesActive,
                count: employees.active,
              ),
              CountTile(
                label: l10n.adminEmployeesOnLeave,
                count: employees.onLeave,
              ),
              CountTile(
                label: l10n.adminTherapistsWithAccess,
                count: employees.therapistsWithClinicalAccess,
              ),
            ],
          ),
        ),
      if (dashboard.therapyActivity case final activity?)
        DashboardSection(
          title: l10n.adminTherapyHeading,
          child: CountTileGrid(
            tiles: <CountTile>[
              CountTile(
                label: l10n.adminTherapyActive,
                count: activity.activeTasks,
              ),
              CountTile(
                label: l10n.adminTherapyAwaitingReview,
                count: activity.awaitingReview,
              ),
              CountTile(
                label: l10n.adminTherapyOverdue,
                count: activity.overdue,
              ),
            ],
          ),
        ),
    ];
    final queues = dashboard.queues;
    if (main.isEmpty && queues.isEmpty) {
      return <Widget>[
        EmptyState(
          message: l10n.adminNothingToShow,
          icon: Icons.dashboard_outlined,
        ),
        const AnnouncementsSection(),
      ];
    }
    return <Widget>[
      DashboardColumns(
        main: main,
        side: <Widget>[
          if (queues.isNotEmpty) _Queues(queues: queues),
          const AnnouncementsSection(),
        ],
      ),
    ];
  }
}

class _TodayOutcomes extends StatelessWidget {
  const _TodayOutcomes({required this.today});

  final api.AdminAppointmentTodayDto today;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Text(
      l10n.adminTodayBreakdown(
        completed: today.completed,
        noShow: today.noShow,
        cancelled: today.cancelled,
      ),
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: CimhansPalette.of(context).textSecondary),
    );
  }
}

String queueLabel(AppLocalizations l10n, api.AdminQueueKind kind) =>
    switch (kind) {
      api.AdminQueueKind.bookingRequests => l10n.queueBookingRequests,
      api.AdminQueueKind.guardianVerifications =>
        l10n.queueGuardianVerifications,
      api.AdminQueueKind.escalations => l10n.queueEscalations,
      api.AdminQueueKind.privacyRequests => l10n.queuePrivacyRequests,
      api.AdminQueueKind.invitations => l10n.queueInvitations,
    };

/// The work queues the user's role handles, with how many items wait in each.
class _Queues extends StatelessWidget {
  const _Queues({required this.queues});

  final List<api.AdminQueueDto> queues;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final number = NumberFormat.decimalPattern(l10n.localeName);
    return DashboardSection(
      title: l10n.adminQueuesHeading,
      child: ItemListCard(
        items: <Widget>[
          for (final queue in queues)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.all(CimhansSpacing.md),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        queueLabel(l10n, queue.kind),
                        style: textTheme.bodyLarge,
                      ),
                    ),
                    const SizedBox(width: CimhansSpacing.sm),
                    Text(
                      number.format(queue.count),
                      style: textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
