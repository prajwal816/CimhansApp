import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/dashboards/dashboard_components.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/test_app.dart';

// The therapist's "Today" (THR-01) against the fake API. Synthetic patients only.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

const SignedIn _therapist = SignedIn(
  accountType: AccountType.therapist,
  permissions: <String>{'patients.view_assigned'},
  fullName: 'Sample Speech Therapist',
  idleLockMinutes: 30,
);

void main() {
  late FakeApi backend;

  setUp(() {
    backend = FakeApi()
      ..on(
        'GET',
        announcementsPath,
        FakeResponse.json(200, announcementPage()),
      );
  });

  Future<void> open(WidgetTester tester, Map<String, Object?> body) async {
    backend.on('GET', therapistDashboardPath, FakeResponse.json(200, body));
    setWindowSize(tester, const Size(400, 3200));
    await pumpRouterApp(
      tester,
      session: _therapist,
      location: AppPaths.therapistHome,
      api: backend,
    );
  }

  testWidgets('count tiles in a row are equally tall, their counts level', (
    tester,
  ) async {
    await open(tester, therapistDashboardBody());
    final tiles = find.byType(CountTile);
    expect(tiles, findsNWidgets(3));
    // Two to a row at this width, and the labels wrap to different numbers of lines.
    final first = tester.getRect(tiles.at(0));
    final second = tester.getRect(tiles.at(1));
    expect(second.top, first.top);
    expect(second.height, first.height);
    double countBottom(int tile, String count) => tester
        .getRect(
          find.descendant(of: tiles.at(tile), matching: find.text(count)),
        )
        .bottom;
    expect(countBottom(1, '3'), countBottom(0, '2'));
  });

  testWidgets('today, the review queue, the next days and the patients', (
    tester,
  ) async {
    await open(tester, therapistDashboardBody());

    expect(find.text('Hello, Sample Speech Therapist'), findsOneWidget);
    expect(find.text('Wednesday 23 December'), findsOneWidget);
    // Counts, each read with its label.
    expect(find.text(l10n.therapistAssignedPatients), findsNWidgets(2));
    expect(find.text(l10n.therapistActiveTasks), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    // Today's appointment: time only; the next days: day and time.
    expect(find.text(l10n.therapistScheduleHeading), findsOneWidget);
    expect(find.text('3:00 PM – 4:00 PM'), findsOneWidget);
    expect(find.text('Mon, 28 Dec, 11:00 AM – 11:45 AM'), findsOneWidget);
    expect(find.text(l10n.appointmentStatusPending), findsOneWidget);
    // Submissions: waiting for review, and recent.
    expect(
      find.text('Sample Child One · sent 22 Dec 2026, 6:30 PM'),
      findsNWidgets(2),
    );
    expect(find.text(l10n.statusSubmitted), findsNWidgets(2));
    // Assigned patients, with the clinic's number where there is one.
    expect(
      find.text(l10n.therapistPatientNumber(number: 'CIM-SAMPLE-0001')),
      findsOneWidget,
    );
    expect(find.text('Sample Child Two'), findsNWidgets(2));
    expect(find.text('Sample announcement'), findsOneWidget);
    // Informs only: no check-in, review or treatment actions before their milestones.
    expect(find.byType(FilledButton), findsNothing);
    for (final word in <String>['%', 'score', 'rank', 'recommend']) {
      expect(find.textContaining(word), findsNothing, reason: word);
    }
  });

  testWidgets('clinical access waiting for approval: no patient information', (
    tester,
  ) async {
    await open(tester, therapistDashboardBody(clinicalAccess: 'pending'));
    expect(find.text(l10n.therapistAccessPending), findsOneWidget);
    expect(find.textContaining('Sample Child'), findsNothing);
    expect(find.text(l10n.therapistScheduleHeading), findsNothing);
    expect(find.text('Sample announcement'), findsOneWidget);
  });

  testWidgets('clinical access withdrawn: says so, shows no patient', (
    tester,
  ) async {
    await open(tester, therapistDashboardBody(clinicalAccess: 'revoked'));
    expect(find.text(l10n.therapistAccessRevoked), findsOneWidget);
    expect(find.textContaining('Sample Child'), findsNothing);
  });

  testWidgets('empty lists say what will appear there', (tester) async {
    await open(tester, therapistDashboardBody(empty: true));
    expect(find.text(l10n.therapistScheduleNone), findsOneWidget);
    expect(find.text(l10n.therapistUpcomingNone), findsOneWidget);
    expect(find.text(l10n.therapistReviewNone), findsOneWidget);
    expect(find.text(l10n.therapistRecentNone), findsOneWidget);
    expect(find.text(l10n.therapistPatientsNone), findsOneWidget);
    expect(find.text('0'), findsNWidgets(3));
  });

  testWidgets('a long list of patients says how many are shown', (
    tester,
  ) async {
    final body = therapistDashboardBody()..['assignedPatientCount'] = 105;
    await open(tester, body);
    expect(
      find.text(l10n.therapistPatientsShown(shown: 2, total: 105)),
      findsOneWidget,
    );
  });

  testWidgets('a failure shows the problem; "Try again" loads it again', (
    tester,
  ) async {
    backend
      ..on(
        'GET',
        therapistDashboardPath,
        FakeResponse.problem(500, 'internal_error'),
      )
      ..on(
        'GET',
        therapistDashboardPath,
        FakeResponse.json(200, therapistDashboardBody()),
      );
    setWindowSize(tester, const Size(400, 3200));
    await pumpRouterApp(
      tester,
      session: _therapist,
      location: AppPaths.therapistHome,
      api: backend,
    );
    expect(find.text(l10n.problemUnavailable), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, l10n.actionRetry));
    await tester.pumpAndSettle();
    expect(find.text('3:00 PM – 4:00 PM'), findsOneWidget);
  });
}
