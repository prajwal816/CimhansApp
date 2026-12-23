import 'dart:async';

import 'package:cimhans_care/app.dart';
import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/routing/app_router.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/core/time/clock.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/fake_auth_gateway.dart';
import '../../helpers/test_app.dart';

// The parent's Home (PAR-01, PAR-02) against the fake API. Synthetic families only.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

const SignedIn _parent = SignedIn(
  accountType: AccountType.parent,
  permissions: <String>{'children.view_own'},
  fullName: 'Sample Parent',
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

  Future<GoRouter> open(
    WidgetTester tester, {
    Size size = const Size(400, 3000),
  }) {
    setWindowSize(tester, size);
    return pumpRouterApp(
      tester,
      session: _parent,
      location: AppPaths.parentHome,
      api: backend,
    );
  }

  Iterable<RecordedRequest> dashboardRequests() =>
      backend.requestsTo('GET', parentDashboardPath);

  testWidgets(
    'headings are read as headings on their own: the page level 1, sections 2',
    (tester) async {
      final semantics = tester.ensureSemantics();
      backend.on(
        'GET',
        parentDashboardPath,
        FakeResponse.json(200, parentDashboardBody()),
      );
      await open(tester);
      final page = tester.getSemantics(find.text('Hello, Sample Parent'));
      expect(page, isSemantics(isHeader: true, label: 'Hello, Sample Parent'));
      expect(page.getSemanticsData().headingLevel, 1);
      // Not merged with the refresh button beside it (on the web that made a landmark of both).
      expect(page.childrenCount, 0);
      for (final title in <String>[
        l10n.parentNextAppointmentHeading,
        l10n.parentCareTeamHeading,
      ]) {
        final section = tester.getSemantics(find.text(title));
        expect(section, isSemantics(isHeader: true, label: title));
        expect(section.getSemanticsData().headingLevel, 2, reason: title);
        expect(section.childrenCount, 0, reason: title);
      }
      semantics.dispose();
    },
  );

  group('Home shows the selected child', () {
    testWidgets('next appointment, due today, counts, feedback and care team', (
      tester,
    ) async {
      backend.on(
        'GET',
        parentDashboardPath,
        FakeResponse.json(200, parentDashboardBody()),
      );
      await open(tester);

      expect(find.text('Hello, Sample Parent'), findsOneWidget);
      // Next appointment, in clinic time.
      expect(find.text(l10n.parentNextAppointmentHeading), findsOneWidget);
      expect(find.text('Wed, 23 Dec, 3:00 PM – 4:00 PM'), findsOneWidget);
      expect(
        find.text('Sample speech therapy with Sample Speech Therapist'),
        findsOneWidget,
      );
      expect(find.text(l10n.consultationModeInPerson), findsOneWidget);
      expect(find.text(l10n.appointmentStatusConfirmed), findsOneWidget);
      // Due today, without a "Submit" button until the activity workflow exists (M06).
      expect(find.text('Due 8:00 PM'), findsOneWidget);
      expect(find.text(l10n.statusAssigned), findsOneWidget);
      // This week's counts: counts only.
      expect(find.text('21 Dec – 27 Dec'), findsOneWidget);
      expect(find.text('2 to do'), findsOneWidget);
      expect(find.text('1 waiting for feedback'), findsOneWidget);
      expect(find.text('3 done'), findsOneWidget);
      // Feedback and care team.
      expect(
        find.text('Synthetic feedback text for Sample Child One.'),
        findsOneWidget,
      );
      expect(
        find.text('Comment · Sample Speech Therapist · 22 Dec 2026'),
        findsOneWidget,
      );
      expect(
        find.text('Speech therapist, Sample speech therapy'),
        findsOneWidget,
      );
      // Announcements and the way to urgent help.
      expect(find.text('Sample announcement'), findsOneWidget);
      expect(find.text(l10n.parentUrgentHelp), findsOneWidget);
      // No buttons for what later milestones build.
      expect(find.textContaining('Book'), findsNothing);
      expect(find.textContaining('Submit'), findsNothing);
      // The first request asks for no particular child.
      expect(dashboardRequests().single.query, isEmpty);
    });

    testWidgets('nothing on Home is a percentage, score or ranking (D3)', (
      tester,
    ) async {
      backend.on(
        'GET',
        parentDashboardPath,
        FakeResponse.json(200, parentDashboardBody()),
      );
      await open(tester);
      for (final word in <String>['%', 'score', 'rank', 'streak', 'progress']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
    });

    testWidgets('a child the clinic has not verified appears by name only', (
      tester,
    ) async {
      backend.on(
        'GET',
        parentDashboardPath,
        FakeResponse.json(200, parentDashboardBody()),
      );
      await open(tester);
      expect(
        find.text(l10n.parentChildPending(name: 'Sample Child Three')),
        findsOneWidget,
      );
      // Not offered as a choice: there is nothing to show for that child yet.
      expect(
        find.widgetWithText(ChoiceChip, 'Sample Child Three'),
        findsNothing,
      );
    });

    testWidgets('with one verified child, its name heads the page', (
      tester,
    ) async {
      backend.on(
        'GET',
        parentDashboardPath,
        FakeResponse.json(
          200,
          parentDashboardBody(
            children: <Map<String, Object?>>[
              linkedChild(sampleChildOneId, 'Sample Child One'),
            ],
          ),
        ),
      );
      await open(tester);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('Sample Child One'), findsOneWidget);
    });

    testWidgets('empty sections say what will appear there', (tester) async {
      backend
        ..on(
          'GET',
          parentDashboardPath,
          FakeResponse.json(
            200,
            parentDashboardBody(
              selected: childSummary(
                sampleChildOneId,
                'Sample Child One',
                empty: true,
              ),
            ),
          ),
        )
        ..only(
          'GET',
          announcementsPath,
          FakeResponse.json(200, announcementPage(empty: true)),
        );
      await open(tester);
      expect(find.text(l10n.parentNextAppointmentNone), findsOneWidget);
      expect(find.text(l10n.parentDueTodayNone), findsOneWidget);
      expect(find.text(l10n.parentFeedbackNone), findsOneWidget);
      expect(find.text(l10n.parentCareTeamNone), findsOneWidget);
      expect(find.text(l10n.announcementsNone), findsOneWidget);
      expect(find.text('0 to do'), findsOneWidget);
    });
  });

  group('choosing a child', () {
    testWidgets('loads that child only and never mixes two children', (
      tester,
    ) async {
      final gate = Completer<void>();
      backend
        ..on(
          'GET',
          parentDashboardPath,
          FakeResponse.json(200, parentDashboardBody()),
        )
        ..on(
          'GET',
          parentDashboardPath,
          FakeResponse.json(
            200,
            parentDashboardBody(
              selected: childSummary(
                sampleChildTwoId,
                'Sample Child Two',
                activityTitle: 'Sample breathing practice',
                toDo: 4,
              ),
            ),
            gate: gate.future,
          ),
        );
      await open(tester);
      expect(
        find.text('Synthetic feedback text for Sample Child One.'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Sample Child Two'));
      await tester.pump();
      // While the second child loads, nothing of the first child is on screen.
      expect(
        find.text('Synthetic feedback text for Sample Child One.'),
        findsNothing,
      );
      expect(find.text('2 to do'), findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(
        find.text('Synthetic feedback text for Sample Child Two.'),
        findsOneWidget,
      );
      expect(find.text('Sample breathing practice'), findsNWidgets(2));
      expect(find.text('4 to do'), findsOneWidget);
      expect(
        find.text('Synthetic feedback text for Sample Child One.'),
        findsNothing,
      );
      expect(dashboardRequests().last.query, <String, String>{
        'patientId': sampleChildTwoId,
      });
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, 'Sample Child Two'),
      );
      expect(chip.selected, isTrue);
    });

    testWidgets(
      'a child that is no longer linked falls back to the first one',
      (tester) async {
        backend
          ..on(
            'GET',
            parentDashboardPath,
            FakeResponse.json(200, parentDashboardBody()),
          )
          ..on(
            'GET',
            parentDashboardPath,
            FakeResponse.problem(404, 'not_found'),
          )
          ..on(
            'GET',
            parentDashboardPath,
            FakeResponse.json(200, parentDashboardBody()),
          );
        await open(tester);
        await tester.tap(find.widgetWithText(ChoiceChip, 'Sample Child Two'));
        await tester.pumpAndSettle();
        final queries = <Map<String, String>>[
          for (final request in dashboardRequests()) request.query,
        ];
        expect(queries, <Map<String, String>>[
          <String, String>{},
          <String, String>{'patientId': sampleChildTwoId},
          <String, String>{},
        ]);
        expect(
          find.text('Synthetic feedback text for Sample Child One.'),
          findsOneWidget,
        );
      },
    );
  });

  group('without a verified child', () {
    testWidgets('explains that the clinic verifies the relationship first', (
      tester,
    ) async {
      backend.on(
        'GET',
        parentDashboardPath,
        FakeResponse.json(
          200,
          parentDashboardBody(
            children: <Map<String, Object?>>[
              linkedChild(
                sampleChildThreeId,
                'Sample Child Three',
                status: 'pending',
              ),
            ],
            noSelection: true,
          ),
        ),
      );
      await open(tester);
      expect(find.text(l10n.parentNoVerifiedChild), findsOneWidget);
      expect(
        find.text(l10n.parentChildPending(name: 'Sample Child Three')),
        findsOneWidget,
      );
      expect(find.text(l10n.parentNextAppointmentHeading), findsNothing);
      expect(find.text(l10n.parentUrgentHelp), findsOneWidget);
    });

    testWidgets('and with no child linked at all', (tester) async {
      backend.on(
        'GET',
        parentDashboardPath,
        FakeResponse.json(
          200,
          parentDashboardBody(
            children: const <Map<String, Object?>>[],
            noSelection: true,
          ),
        ),
      );
      await open(tester);
      expect(find.text(l10n.parentNoVerifiedChild), findsOneWidget);
      expect(find.byType(NoticeBanner), findsNothing);
    });
  });

  group('failures', () {
    testWidgets('show the problem and try again on request', (tester) async {
      backend
        ..on(
          'GET',
          parentDashboardPath,
          FakeResponse.problem(503, 'service_unavailable'),
        )
        ..on(
          'GET',
          parentDashboardPath,
          FakeResponse.json(200, parentDashboardBody()),
        );
      await open(tester);
      expect(find.text(l10n.problemUnavailable), findsOneWidget);
      expect(find.text('Reference: synthetic-request-id'), findsOneWidget);
      // Nothing retries by itself.
      await tester.pump(const Duration(minutes: 1));
      expect(dashboardRequests(), hasLength(1));

      await tester.tap(find.widgetWithText(FilledButton, l10n.actionRetry));
      await tester.pumpAndSettle();
      expect(find.text('2 to do'), findsOneWidget);
      expect(dashboardRequests(), hasLength(2));
    });

    testWidgets('without a connection, say so', (tester) async {
      backend.on('GET', parentDashboardPath, const FakeResponse.network());
      await open(tester);
      expect(find.text(l10n.problemNetwork), findsOneWidget);
      // The way to urgent help stays.
      expect(find.text(l10n.parentUrgentHelp), findsOneWidget);
    });

    testWidgets('announcements failing leave the rest of Home usable', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          parentDashboardPath,
          FakeResponse.json(200, parentDashboardBody()),
        )
        ..only(
          'GET',
          announcementsPath,
          FakeResponse.problem(503, 'service_unavailable'),
        )
        ..on(
          'GET',
          announcementsPath,
          FakeResponse.json(200, announcementPage()),
        );
      await open(tester);
      expect(find.text(l10n.announcementsUnavailable), findsOneWidget);
      expect(find.text('2 to do'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, l10n.actionRetry));
      await tester.pumpAndSettle();
      expect(find.text('Sample announcement'), findsOneWidget);
    });

    testWidgets('a sign-in that ended leaves Home for the sign-in screen', (
      tester,
    ) async {
      final auth = FakeAuthGateway();
      addTearDown(auth.close);
      final api = FakeApi()
        ..on(
          'GET',
          '/api/v1/me',
          FakeResponse.json(
            200,
            meBody(permissions: <String>['children.view_own']),
          ),
        )
        // Signed out everywhere meanwhile: the API refuses the sign-in from now on.
        ..on(
          'GET',
          '/api/v1/me',
          FakeResponse.problem(401, 'authentication_required'),
        )
        ..on(
          'GET',
          announcementsPath,
          FakeResponse.json(200, announcementPage()),
        )
        ..on(
          'GET',
          parentDashboardPath,
          FakeResponse.problem(401, 'authentication_required'),
        );
      setWindowSize(tester, const Size(400, 3000));
      auth.emit(
        const AuthAccount(
          uid: 'synthetic-uid',
          email: 'sample.parent@example.com',
          emailVerified: true,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            ...fakeBackendOverrides(auth, api),
            clockProvider.overrideWithValue(() => sampleNow),
          ],
          child: const CimhansCareApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CimhansCareApp)),
      );
      expect(currentLocation(container.read(routerProvider)), AppPaths.signIn);
      expect(find.text(l10n.signInEnded), findsOneWidget);
      expect(find.textContaining('Sample Child'), findsNothing);
      expect(auth.calls, contains('signOut'));
    });
  });

  testWidgets('"Need urgent help?" opens Support', (tester) async {
    backend
      ..on(
        'GET',
        parentDashboardPath,
        FakeResponse.json(200, parentDashboardBody()),
      )
      ..on('GET', clinicPath, FakeResponse.json(200, clinicBody()));
    final router = await open(tester);
    await tester.tap(find.text(l10n.parentUrgentHelp));
    await tester.pumpAndSettle();
    expect(currentLocation(router), AppPaths.parentSupport);
    expect(find.text('Sample urgent-help line'), findsOneWidget);
  });

  testWidgets('"Refresh" loads Home again', (tester) async {
    backend.on(
      'GET',
      parentDashboardPath,
      FakeResponse.json(200, parentDashboardBody()),
    );
    await open(tester);
    await tester.tap(find.byTooltip(l10n.actionRefresh));
    await tester.pumpAndSettle();
    expect(dashboardRequests(), hasLength(2));
    expect(backend.requestsTo('GET', announcementsPath), hasLength(2));
  });

  group('signing out', () {
    const verifiedOne = AuthAccount(
      uid: 'synthetic-uid-one',
      email: 'sample.parent.one@example.com',
      emailVerified: true,
    );
    const verifiedTwo = AuthAccount(
      uid: 'synthetic-uid-two',
      email: 'sample.parent.two@example.com',
      emailVerified: true,
    );

    testWidgets('leaves nothing of the previous family on screen', (
      tester,
    ) async {
      final auth = FakeAuthGateway();
      addTearDown(auth.close);
      final api = FakeApi()
        ..on(
          'GET',
          '/api/v1/me',
          FakeResponse.json(
            200,
            meBody(
              permissions: <String>['children.view_own'],
              fullName: 'Sample Parent One',
            ),
          ),
        )
        ..on(
          'GET',
          '/api/v1/me',
          FakeResponse.json(
            200,
            meBody(
              permissions: <String>['children.view_own'],
              fullName: 'Sample Parent Two',
            ),
          ),
        )
        ..on(
          'GET',
          announcementsPath,
          FakeResponse.json(200, announcementPage()),
        )
        // Parent One: first child, then the second; then Parent Two's only child.
        ..on(
          'GET',
          parentDashboardPath,
          FakeResponse.json(200, parentDashboardBody()),
        )
        ..on(
          'GET',
          parentDashboardPath,
          FakeResponse.json(
            200,
            parentDashboardBody(
              selected: childSummary(sampleChildTwoId, 'Sample Child Two'),
            ),
          ),
        )
        ..on(
          'GET',
          parentDashboardPath,
          FakeResponse.json(
            200,
            parentDashboardBody(
              children: <Map<String, Object?>>[
                linkedChild(sampleChildThreeId, 'Sample Child Three'),
              ],
              selected: childSummary(sampleChildThreeId, 'Sample Child Three'),
            ),
          ),
        );
      setWindowSize(tester, const Size(400, 3000));
      auth.emit(verifiedOne);
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            ...fakeBackendOverrides(auth, api),
            clockProvider.overrideWithValue(() => sampleNow),
          ],
          child: const CimhansCareApp(),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(CimhansCareApp)),
      );
      expect(find.text('Hello, Sample Parent One'), findsOneWidget);
      // Parent One chooses the second child.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Sample Child Two'));
      await tester.pumpAndSettle();

      await container.read(sessionProvider.notifier).signOut();
      await tester.pumpAndSettle();
      expect(find.textContaining('Sample Child'), findsNothing);

      auth.emit(verifiedTwo);
      await tester.pumpAndSettle();
      expect(
        currentLocation(container.read(routerProvider)),
        AppPaths.parentHome,
      );
      expect(find.text('Hello, Sample Parent Two'), findsOneWidget);
      expect(find.text('Sample Child Three'), findsOneWidget);
      expect(find.textContaining('Sample Child One'), findsNothing);
      expect(find.textContaining('Sample Child Two'), findsNothing);
      // The previous family's choice of child was not carried over.
      final queries = <Map<String, String>>[
        for (final request in api.requestsTo('GET', parentDashboardPath))
          request.query,
      ];
      expect(queries, <Map<String, String>>[
        <String, String>{},
        <String, String>{'patientId': sampleChildTwoId},
        <String, String>{},
      ]);
    });
  });
}
