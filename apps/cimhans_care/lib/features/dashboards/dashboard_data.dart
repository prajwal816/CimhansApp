import 'dart:async';

import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/api/api_providers.dart';
import 'package:cimhans_care/core/api/data_changes.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The data of the three first screens (M03). Every call goes to an endpoint that checks the
// caller's permissions and relationships itself (docs/04-api-spec.md § M03); the app adds
// nothing it did not get from there. None of it is stored: it lives in memory while a screen
// shows it, and belongs to one sign-in.

/// The sign-in the dashboard data belongs to. Data loaded for one sign-in is never shown for the
/// next (docs/06-ui-spec.md §7 "Session ended: no data left on screen"): every provider below
/// watches this one and starts again when it changes.
final dashboardSessionProvider = Provider<SignedIn?>((ref) {
  final session = ref.watch(sessionProvider);
  return session is SignedIn ? session : null;
});

/// Runs [call] for the current sign-in. Without one (the moment between signing out and leaving
/// the screen) nothing is requested and the screen keeps showing "loading".
Future<T> _forSignedIn<T>(Ref ref, Future<T> Function(api.CimhansApi) call) {
  if (ref.watch(dashboardSessionProvider) == null) {
    return Completer<T>().future;
  }
  final client = ref.watch(cimhansApiProvider);
  return callApi(() => call(client));
}

/// The child a parent chose on Home; null means the first verified child. In memory only,
/// cleared when the sign-in changes. Changing it loads that child's summary; nothing of the
/// previous child stays on screen.
class SelectedChild extends Notifier<String?> {
  @override
  String? build() {
    ref.watch(dashboardSessionProvider);
    return null;
  }

  void select(String patientId) => state = patientId;

  /// Back to the first verified child, for example when the chosen one is no longer linked.
  void clear() => state = null;
}

final selectedChildProvider = NotifierProvider<SelectedChild, String?>(
  SelectedChild.new,
);

// Failures are shown with a "Try again" button; nothing retries by itself. A change the API
// accepted (dataChangesProvider) loads the dashboards again: the parent's children, the
// therapist's patients and the admin's queues may have changed.

final parentDashboardProvider =
    FutureProvider.autoDispose<api.ParentDashboardDto>((ref) {
      final patientId = ref.watch(selectedChildProvider);
      ref.watch(dataChangesProvider);
      return _forSignedIn(
        ref,
        (client) => client.dashboards.parentDashboardGet(patientId: patientId),
      );
    }, retry: (_, _) => null);

final therapistDashboardProvider =
    FutureProvider.autoDispose<api.TherapistDashboardDto>((ref) {
      ref.watch(dataChangesProvider);
      return _forSignedIn(
        ref,
        (client) => client.dashboards.therapistDashboardGet(),
      );
    }, retry: (_, _) => null);

final adminDashboardProvider =
    FutureProvider.autoDispose<api.AdminDashboardDto>((ref) {
      ref.watch(dataChangesProvider);
      return _forSignedIn(
        ref,
        (client) => client.dashboards.adminDashboardGet(),
      );
    }, retry: (_, _) => null);

/// Announcements shown on a dashboard: the newest few.
const int dashboardAnnouncementCount = 3;

final announcementsProvider =
    FutureProvider.autoDispose<api.AnnouncementPageDto>(
      (ref) => _forSignedIn(
        ref,
        (client) => client.announcements.announcementsList(
          limit: dashboardAnnouncementCount,
        ),
      ),
      retry: (_, _) => null,
    );

/// Clinic information for the support screen (PAR-14): contact details, hours, urgent-help
/// numbers and the messaging notice, all from the clinic's settings.
final clinicInformationProvider = FutureProvider.autoDispose<api.ClinicDto>(
  (ref) => _forSignedIn(ref, (client) => client.clinic.clinicInformation()),
  retry: (_, _) => null,
);

/// The problem behind a failed dashboard request.
ApiProblem problemOf(Object error) =>
    error is ApiProblem ? error : ApiProblem.unexpectedResponse;
