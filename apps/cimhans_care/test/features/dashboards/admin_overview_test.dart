import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/dashboards/admin_overview_page.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/test_app.dart';

// The admin's clinic overview (ADM-01, criterion D4) against the fake API. Counts only.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

/// [text] on the overview page itself, not in the navigation (which also says "Patients" and
/// "Appointments").
Finder _onPage(String text) => find.descendant(
  of: find.byType(AdminOverviewPage),
  matching: find.text(text),
);

/// A tooltip of the chart (it is kept out of the semantics tree: each day has its own label).
Finder _tooltip(String message) => find.byWidgetPredicate(
  (widget) => widget is Tooltip && widget.message == message,
);

const SignedIn _admin = SignedIn(
  accountType: AccountType.admin,
  fullName: 'Sample Clinic Admin',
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

  Future<void> open(
    WidgetTester tester,
    Map<String, Object?> body, {
    Size size = const Size(400, 3600),
  }) async {
    backend.on('GET', adminDashboardPath, FakeResponse.json(200, body));
    setWindowSize(tester, size);
    await pumpRouterApp(
      tester,
      session: _admin,
      location: AppPaths.adminHome,
      api: backend,
    );
  }

  testWidgets('every section the role may see, and the queues', (tester) async {
    await open(tester, adminDashboardBody());

    expect(find.text(l10n.adminOverviewTitle), findsOneWidget);
    expect(find.text('Wednesday 23 December'), findsOneWidget);
    for (final heading in <String>[
      l10n.adminPatientsHeading,
      l10n.adminEmployeesHeading,
      l10n.adminAppointmentsHeading,
      l10n.adminTherapyHeading,
      l10n.adminQueuesHeading,
      l10n.chartWeekTitle,
    ]) {
      expect(_onPage(heading), findsOneWidget, reason: heading);
    }
    expect(find.text(l10n.adminPatientsRegistered), findsOneWidget);
    expect(find.text(l10n.adminTherapistsWithAccess), findsOneWidget);
    expect(
      find.text(
        l10n.adminTodayBreakdown(completed: 0, noShow: 0, cancelled: 1),
      ),
      findsOneWidget,
    );
    expect(find.text(l10n.queueGuardianVerifications), findsOneWidget);
    expect(find.text(l10n.queueInvitations), findsOneWidget);
    // No patient names and no clinical information on this screen (06 §6.4).
    expect(find.textContaining('Sample Child'), findsNothing);
    for (final word in <String>['%', 'score', 'rank', 'revenue', 'fee']) {
      expect(find.textContaining(word), findsNothing, reason: word);
    }
  });

  testWidgets('the weekly chart reads each day with its numbers', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await open(tester, adminDashboardBody());
    expect(find.text(l10n.chartConfirmed), findsOneWidget);
    expect(find.text(l10n.chartCancelled), findsOneWidget);
    // Every day the server sends, Sunday included: the bars add up to the week's count.
    for (final weekday in <String>[
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ]) {
      expect(find.text(weekday), findsOneWidget, reason: weekday);
    }
    expect(
      find.bySemanticsLabel(
        l10n.chartDaySummary(
          day: 'Tuesday 22 December',
          confirmed: 2,
          cancelled: 1,
        ),
      ),
      findsOneWidget,
    );
    expect(
      _tooltip(
        l10n.chartDaySummary(
          day: 'Thursday 24 December',
          confirmed: 0,
          cancelled: 0,
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        l10n.chartDaySummary(
          day: 'Sunday 27 December',
          confirmed: 0,
          cancelled: 0,
        ),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('"Show as table" gives the same numbers as a table', (
    tester,
  ) async {
    await open(tester, adminDashboardBody());
    await tester.tap(find.widgetWithText(TextButton, l10n.chartShowTable));
    await tester.pumpAndSettle();
    expect(find.byType(Table), findsOneWidget);
    expect(find.text(l10n.chartDay), findsOneWidget);
    expect(find.text('Monday 21 December'), findsOneWidget);
    expect(find.text('Saturday 26 December'), findsOneWidget);
    expect(find.text('Sunday 27 December'), findsOneWidget);
    final table = find.byType(Table);
    expect(
      find.descendant(of: table, matching: find.text('2')),
      findsNWidgets(2),
    );
    await tester.tap(find.widgetWithText(TextButton, l10n.chartShowChart));
    await tester.pumpAndSettle();
    expect(find.byType(Table), findsNothing);
    expect(find.text('Mon'), findsOneWidget);
  });

  testWidgets('a week without appointments says so instead of a chart', (
    tester,
  ) async {
    await open(tester, adminDashboardBody(emptyWeek: true));
    expect(find.text(l10n.chartNoAppointments), findsOneWidget);
    expect(find.text(l10n.chartShowTable), findsNothing);
  });

  testWidgets('only the sections the API sent: front desk', (tester) async {
    await open(
      tester,
      adminDashboardBody(
        patients: false,
        employees: false,
        therapyActivity: false,
        queues: <Map<String, Object?>>[
          <String, Object?>{'kind': 'booking_requests', 'count': 2},
          <String, Object?>{'kind': 'guardian_verifications', 'count': 0},
        ],
      ),
    );
    expect(_onPage(l10n.adminAppointmentsHeading), findsOneWidget);
    expect(_onPage(l10n.adminPatientsHeading), findsNothing);
    expect(find.text(l10n.adminEmployeesHeading), findsNothing);
    expect(find.text(l10n.adminTherapyHeading), findsNothing);
    expect(find.text(l10n.queueBookingRequests), findsOneWidget);
    expect(find.text(l10n.queuePrivacyRequests), findsNothing);
  });

  testWidgets('only queues: super admin', (tester) async {
    await open(
      tester,
      adminDashboardBody(
        patients: false,
        employees: false,
        appointments: false,
        therapyActivity: false,
        queues: <Map<String, Object?>>[
          <String, Object?>{'kind': 'escalations', 'count': 1},
          <String, Object?>{'kind': 'privacy_requests', 'count': 1},
          <String, Object?>{'kind': 'invitations', 'count': 0},
        ],
      ),
    );
    expect(find.text(l10n.adminQueuesHeading), findsOneWidget);
    expect(find.text(l10n.queuePrivacyRequests), findsOneWidget);
    expect(_onPage(l10n.adminAppointmentsHeading), findsNothing);
    expect(find.text(l10n.chartWeekTitle), findsNothing);
  });

  testWidgets('a role without any section is told so', (tester) async {
    await open(
      tester,
      adminDashboardBody(
        patients: false,
        employees: false,
        appointments: false,
        therapyActivity: false,
        queues: const <Map<String, Object?>>[],
      ),
    );
    expect(find.text(l10n.adminNothingToShow), findsOneWidget);
    expect(find.text('Sample announcement'), findsOneWidget);
  });

  testWidgets('a refusal shows the problem with "Try again"', (tester) async {
    backend
      ..on('GET', adminDashboardPath, FakeResponse.problem(403, 'forbidden'))
      ..on(
        'GET',
        adminDashboardPath,
        FakeResponse.json(200, adminDashboardBody()),
      );
    setWindowSize(tester, const Size(400, 3600));
    await pumpRouterApp(
      tester,
      session: _admin,
      location: AppPaths.adminHome,
      api: backend,
    );
    expect(find.text('Synthetic problem forbidden'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, l10n.actionRetry));
    await tester.pumpAndSettle();
    expect(_onPage(l10n.adminPatientsHeading), findsOneWidget);
  });

  testWidgets('two columns on a wide screen', (tester) async {
    await open(tester, adminDashboardBody(), size: const Size(1440, 2400));
    final queues = tester.getTopLeft(_onPage(l10n.adminQueuesHeading));
    final patients = tester.getTopLeft(_onPage(l10n.adminPatientsHeading));
    expect(queues.dx, greaterThan(patients.dx));
    expect(queues.dy, patients.dy);
  });
}
