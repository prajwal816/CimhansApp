import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/core/time/clock.dart';
import 'package:cimhans_care/features/dashboards/dashboard_components.dart';
import 'package:cimhans_care/features/dashboards/dashboard_data.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The therapist's "Today" (THR-01, `06-ui-spec.md` §6.3): today's appointments, submissions
/// waiting for review, the next seven days, recent submissions and the assigned patients.
///
/// Only patients the therapist is currently assigned to, with approved clinical access, appear
/// (the API decides). Check-in and session actions (M05) and the review workflow (M06) come
/// with their milestones; until then the lists only inform. Nothing here recommends treatment.
class TherapistTodayPage extends ConsumerWidget {
  const TherapistTodayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(sessionProvider);
    final today = ClinicTime.day(ref.watch(clockProvider)());
    recheckSessionOnFailure(ref, therapistDashboardProvider);
    loadAnnouncements(ref);
    final dashboard = ref.watch(therapistDashboardProvider);
    return DashboardPage(
      children: <Widget>[
        DashboardHeader(
          title: greetingFor(l10n, session),
          subtitle: ClinicTime.fullDay(today, l10n.localeName),
          onRefresh: () {
            ref
              ..invalidate(therapistDashboardProvider)
              ..invalidate(announcementsProvider);
          },
        ),
        ...dashboard.when(
          data: (value) => _content(l10n, value),
          error: (error, _) => <Widget>[
            DashboardError(
              error: error,
              onRetry: () => ref.invalidate(therapistDashboardProvider),
            ),
          ],
          loading: () => const <Widget>[LoadingSkeleton(lines: 6)],
        ),
      ],
    );
  }

  List<Widget> _content(
    AppLocalizations l10n,
    api.TherapistDashboardDto dashboard,
  ) {
    final access = dashboard.clinicalAccess;
    if (access != api.ClinicalAccessState.approved) {
      return <Widget>[
        NoticeBanner(
          message: access == api.ClinicalAccessState.pending
              ? l10n.therapistAccessPending
              : l10n.therapistAccessRevoked,
          tone: StatusTone.warning,
        ),
        const SizedBox(height: CimhansSpacing.lg),
        const AnnouncementsSection(),
      ];
    }
    return <Widget>[
      CountTileGrid(
        tiles: <CountTile>[
          CountTile(
            label: l10n.therapistAssignedPatients,
            count: dashboard.assignedPatientCount,
          ),
          CountTile(
            label: l10n.therapistActiveTasks,
            count: dashboard.activeTaskCount,
          ),
          CountTile(
            label: l10n.therapistAwaitingReview,
            count: dashboard.awaitingReviewCount,
          ),
        ],
      ),
      const SizedBox(height: CimhansSpacing.lg),
      DashboardColumns(
        main: <Widget>[
          _Schedule(
            title: l10n.therapistScheduleHeading,
            empty: l10n.therapistScheduleNone,
            appointments: dashboard.today,
            withDay: false,
          ),
          _Submissions(
            title: l10n.therapistAwaitingReview,
            empty: l10n.therapistReviewNone,
            submissions: dashboard.awaitingReview,
          ),
          _Schedule(
            title: l10n.therapistUpcomingHeading,
            empty: l10n.therapistUpcomingNone,
            appointments: dashboard.upcoming,
            withDay: true,
          ),
        ],
        side: <Widget>[
          _Submissions(
            title: l10n.therapistRecentHeading,
            empty: l10n.therapistRecentNone,
            submissions: dashboard.recentSubmissions,
          ),
          _AssignedPatients(
            patients: dashboard.assignedPatients,
            total: dashboard.assignedPatientCount,
          ),
          const AnnouncementsSection(),
        ],
      ),
    ];
  }
}

class _Schedule extends StatelessWidget {
  const _Schedule({
    required this.title,
    required this.empty,
    required this.appointments,
    required this.withDay,
  });

  final String title;
  final String empty;
  final List<api.TherapistAppointmentDto> appointments;

  /// Shows the day as well as the time (for appointments after today).
  final bool withDay;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DashboardSection(
      title: title,
      child: appointments.isEmpty
          ? SectionNote(message: empty)
          : ItemListCard(
              items: <Widget>[
                for (final appointment in appointments)
                  ItemRow(
                    title: withDay
                        ? appointmentSlot(
                            l10n,
                            appointment.startsAt,
                            appointment.endsAt,
                          )
                        : appointmentTimes(
                            l10n,
                            appointment.startsAt,
                            appointment.endsAt,
                          ),
                    lines: <String>[
                      appointment.patientName,
                      appointment.serviceName,
                      consultationModeLabel(l10n, appointment.mode),
                    ],
                    status: appointmentStatusChip(l10n, appointment.status),
                  ),
              ],
            ),
    );
  }
}

class _Submissions extends StatelessWidget {
  const _Submissions({
    required this.title,
    required this.empty,
    required this.submissions,
  });

  final String title;
  final String empty;
  final List<api.SubmittedActivityDto> submissions;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DashboardSection(
      title: title,
      child: submissions.isEmpty
          ? SectionNote(message: empty)
          : ItemListCard(
              items: <Widget>[
                for (final submission in submissions)
                  ItemRow(
                    title: submission.title,
                    lines: <String>[
                      l10n.therapistSubmittedBy(
                        patient: submission.patientName,
                        date: ClinicTime.dateTime(
                          submission.submittedAt,
                          l10n.localeName,
                        ),
                      ),
                    ],
                    status: occurrenceStatusChip(l10n, submission.status),
                  ),
              ],
            ),
    );
  }
}

class _AssignedPatients extends StatelessWidget {
  const _AssignedPatients({required this.patients, required this.total});

  final List<api.AssignedPatientDto> patients;
  final int total;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    return DashboardSection(
      title: l10n.therapistAssignedPatients,
      child: patients.isEmpty
          ? SectionNote(message: l10n.therapistPatientsNone)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                ItemListCard(
                  items: <Widget>[
                    for (final patient in patients)
                      ItemRow(
                        title: patient.displayName,
                        lines: <String>[
                          if (patient.patientNumber case final number?)
                            l10n.therapistPatientNumber(number: number),
                          if (patient.services.isNotEmpty)
                            patient.services.join(', '),
                        ],
                      ),
                  ],
                ),
                if (total > patients.length)
                  Padding(
                    padding: const EdgeInsets.only(top: CimhansSpacing.xs),
                    child: Text(
                      l10n.therapistPatientsShown(
                        shown: patients.length,
                        total: total,
                      ),
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: palette.textSecondary),
                    ),
                  ),
              ],
            ),
    );
  }
}
