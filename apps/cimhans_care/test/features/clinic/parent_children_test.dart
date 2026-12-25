import 'dart:async';

import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/features/clinic/parent_children.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/clinic_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/test_app.dart';

// A parent's children, registration, child profile, care team and the directory (PAR-03, PAR-04,
// PAR-07, PAR-13) against the fake API. The API decides what a parent may see; these tests check
// that the app shows exactly that and nothing more.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

const String _children = '$v1/parent/children';
String _child(String id) => '$v1/parent/children/$id';
String _careTeam(String id) => '$v1/parent/children/$id/care-team';
const String _directory = '$v1/directory/employees';
const String _filters = '$v1/directory/filters';

Finder _onPage<T>(Finder matching) =>
    find.descendant(of: find.byType(T), matching: matching);

/// Picks the first day of the month the date picker opens at.
Future<void> _pickFirstOfMonth(WidgetTester tester, String fieldLabel) async {
  await tester.tap(find.text(fieldLabel));
  await settle(tester);
  await tester.tap(find.text('1').last);
  await tester.tap(find.text('OK'));
  await settle(tester);
}

Future<void> _choose(WidgetTester tester, String field, String option) async {
  await tester.tap(find.text(field));
  await settle(tester);
  await tester.tap(find.text(option).last);
  await settle(tester);
}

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

  Future<void> open(WidgetTester tester, String location) async {
    setWindowSize(tester, const Size(800, 3000));
    await pumpRouterApp(
      tester,
      session: parentSession,
      location: location,
      api: backend,
    );
    await settle(tester);
  }

  group('children', () {
    testWidgets(
      'verified, waiting and refused links, each with what comes next',
      (tester) async {
        backend
          ..on('GET', _children, FakeResponse.json(200, childListBody()))
          ..on(
            'GET',
            _child(sampleChildOneId),
            FakeResponse.json(200, childProfileBody()),
          );
        await open(tester, ParentChildrenPaths.list);

        expect(find.text('Sample Child One'), findsOneWidget);
        expect(
          find.text(l10n.childPatientNumber(number: 'CIM-SAMPLE-0001')),
          findsOneWidget,
        );
        // Only the verified child has a status: the others' details are not the parent's yet.
        expect(find.text(l10n.patientStatusActive), findsOneWidget);
        expect(find.text(l10n.childLinkPending), findsOneWidget);
        expect(find.text(l10n.childPendingGuidance), findsOneWidget);
        expect(find.text(l10n.childLinkRejected), findsOneWidget);
        expect(find.text(l10n.childRejectedGuidance), findsOneWidget);

        // Waiting and refused registrations do not open.
        await tester.tap(find.text('Sample Child Three'));
        await settle(tester);
        expect(backend.requestsTo('GET', _child(sampleChildThreeId)), isEmpty);

        await tester.tap(find.text('Sample Child One'));
        await settle(tester);
        expect(find.text(l10n.childProfileTitle), findsOneWidget);
      },
    );

    testWidgets('a row that opens a child is a button for screen readers', (
      tester,
    ) async {
      backend.on('GET', _children, FakeResponse.json(200, childListBody()));
      await open(tester, ParentChildrenPaths.list);
      expect(
        tester.getSemantics(find.text('Sample Child One')),
        isSemantics(isButton: true, hasTapAction: true),
      );
      // A registration still waiting opens nothing, so it is no button.
      expect(
        tester.getSemantics(find.text('Sample Child Three')),
        isSemantics(isButton: false, hasTapAction: false),
      );
    });

    testWidgets('without children, the empty state leads to registration', (
      tester,
    ) async {
      backend.on(
        'GET',
        _children,
        FakeResponse.json(200, childListBody(items: <Map<String, Object?>>[])),
      );
      await open(tester, ParentChildrenPaths.list);
      expect(find.text(l10n.childrenEmpty), findsOneWidget);
      await tester.tap(
        find.widgetWithText(FilledButton, l10n.childrenRegister).last,
      );
      await settle(tester);
      expect(find.text(l10n.registerChildTitle), findsOneWidget);
    });

    testWidgets('a failure offers to try again and says which request failed', (
      tester,
    ) async {
      backend
        ..on('GET', _children, FakeResponse.problem(500, 'internal_error'))
        ..on('GET', _children, FakeResponse.json(200, childListBody()));
      await open(tester, ParentChildrenPaths.list);
      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.textContaining('synthetic-request-id'), findsOneWidget);
      await tester.tap(find.text(l10n.actionRetry));
      await settle(tester);
      expect(find.text('Sample Child One'), findsOneWidget);
    });
  });

  group('registration', () {
    testWidgets(
      'checks the form, asks for confirmation, then waits for the clinic',
      (tester) async {
        backend.on(
          'POST',
          _children,
          FakeResponse.json(
            201,
            childItem(sampleChildThreeId, 'Sample', linkStatus: 'pending'),
          ),
        );
        await open(tester, ParentChildrenPaths.register);

        await tester.tap(find.text(l10n.registerChildReview));
        await settle(tester);
        expect(find.text(l10n.registerChildFirstNameError), findsOneWidget);
        expect(find.text(l10n.registerChildDateOfBirthError), findsOneWidget);
        expect(find.text(l10n.registerChildRelationshipError), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextField, l10n.registerChildFirstName),
          '  Sample  ',
        );
        await _pickFirstOfMonth(tester, l10n.registerChildDateOfBirth);
        await _choose(
          tester,
          l10n.registerChildRelationship,
          l10n.relationshipMother,
        );
        await tester.tap(find.text(l10n.registerChildReview));
        await settle(tester);

        // A confirmation step before anything is sent.
        expect(find.text(l10n.registerChildConfirmTitle), findsOneWidget);
        expect(backend.requestsTo('POST', _children), isEmpty);
        await tester.tap(find.text(l10n.registerChildConfirm));
        await settle(tester);

        final sent = backend.requestsTo('POST', _children).single.body! as Map;
        expect(sent['firstName'], 'Sample');
        expect(sent['dateOfBirth'], '2026-12-01');
        expect(sent['relationship'], 'mother');
        expect(sent['preferredLanguage'], 'en');
        expect(sent.containsKey('lastName'), isFalse);
        expect(
          find.text(l10n.registerChildDoneMessage(name: 'Sample')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'back from a registration, the list and the home page show the new child',
      (tester) async {
        final pending = childItem(
          sampleChildThreeId,
          'Sample',
          linkStatus: 'pending',
        );
        backend
          ..on(
            'GET',
            parentDashboardPath,
            FakeResponse.json(200, parentDashboardBody()),
          )
          // The list beneath the registration: empty, then with the new child.
          ..on(
            'GET',
            _children,
            FakeResponse.json(
              200,
              childListBody(items: <Map<String, Object?>>[]),
            ),
          )
          ..on(
            'GET',
            _children,
            FakeResponse.json(
              200,
              childListBody(items: <Map<String, Object?>>[pending]),
            ),
          )
          ..on('POST', _children, FakeResponse.json(201, pending));
        await open(tester, ParentChildrenPaths.register);
        expect(backend.requestsTo('GET', _children), hasLength(1));
        expect(backend.requestsTo('GET', parentDashboardPath), hasLength(1));

        await tester.enterText(
          find.widgetWithText(TextField, l10n.registerChildFirstName),
          'Sample',
        );
        await _pickFirstOfMonth(tester, l10n.registerChildDateOfBirth);
        await _choose(
          tester,
          l10n.registerChildRelationship,
          l10n.relationshipMother,
        );
        await tester.tap(find.text(l10n.registerChildReview));
        await settle(tester);
        await tester.tap(find.text(l10n.registerChildConfirm));
        await settle(tester);

        // Accepted: the pages beneath load again while this one shows the outcome.
        expect(backend.requestsTo('GET', _children), hasLength(2));
        expect(backend.requestsTo('GET', parentDashboardPath), hasLength(2));

        await tester.tap(find.text(l10n.registerChildBackToList));
        await settle(tester);
        expect(find.text('Sample'), findsOneWidget);
        expect(find.text(l10n.childLinkPending), findsOneWidget);
        expect(find.text(l10n.childrenEmpty), findsNothing);
        expect(backend.requestsTo('GET', _children), hasLength(2));
      },
    );

    testWidgets('while the details are checked, none of them can change', (
      tester,
    ) async {
      await open(tester, ParentChildrenPaths.register);
      await tester.enterText(
        find.widgetWithText(TextField, l10n.registerChildFirstName),
        'Sample',
      );
      await _pickFirstOfMonth(tester, l10n.registerChildDateOfBirth);
      await _choose(
        tester,
        l10n.registerChildRelationship,
        l10n.relationshipMother,
      );
      await tester.tap(find.text(l10n.registerChildReview));
      await settle(tester);
      expect(find.text(l10n.registerChildConfirmTitle), findsOneWidget);

      // The date: a button for screen readers, switched off; no date picker opens.
      final date = find.bySemanticsLabel(
        RegExp('^${RegExp.escape(l10n.registerChildDateOfBirth)}'),
      );
      expect(
        tester.getSemantics(date),
        isSemantics(isButton: true, isEnabled: false),
      );
      await tester.tap(find.text(l10n.registerChildDateOfBirth));
      await settle(tester);
      expect(find.byType(DatePickerDialog), findsNothing);
      // The choices: no menu opens.
      await tester.tap(find.text(l10n.relationshipMother));
      await settle(tester);
      expect(find.text(l10n.relationshipFather), findsNothing);

      // "Change details" opens the form again.
      await tester.tap(find.text(l10n.registerChildEdit));
      await settle(tester);
      expect(
        tester.getSemantics(date),
        isSemantics(isButton: true, isEnabled: true, hasTapAction: true),
      );
      await tester.tap(find.text(l10n.registerChildDateOfBirth));
      await settle(tester);
      expect(find.byType(DatePickerDialog), findsOneWidget);
    });

    testWidgets(
      'a typed date is read day first, as dates are written in India',
      (tester) async {
        await open(tester, ParentChildrenPaths.register);
        await tester.tap(find.text(l10n.registerChildDateOfBirth));
        await settle(tester);
        await tester.tap(find.byTooltip('Switch to input'));
        await settle(tester);

        // Read month first, this would be 4 March.
        expect(find.text('dd/mm/yyyy'), findsOneWidget);
        await tester.enterText(
          find.descendant(
            of: find.byType(DatePickerDialog),
            matching: find.byType(TextField),
          ),
          '03/04/2020',
        );
        await tester.tap(find.text('OK'));
        await settle(tester);
        expect(find.byType(DatePickerDialog), findsNothing);
        expect(find.text('3 Apr 2020'), findsOneWidget);
      },
    );

    testWidgets('the typed date gets a keyboard that can type the "/"', (
      tester,
    ) async {
      await open(tester, ParentChildrenPaths.register);
      await tester.tap(find.text(l10n.registerChildDateOfBirth));
      await settle(tester);
      await tester.tap(find.byTooltip('Switch to input'));
      await settle(tester);
      // A date keyboard can be digits only (a Galaxy A34's own keyboard was, M04), and
      // digits alone are no date the picker accepts.
      final field = tester.widget<TextField>(
        find.descendant(
          of: find.byType(DatePickerDialog),
          matching: find.byType(TextField),
        ),
      );
      expect(field.keyboardType, TextInputType.text);
    });

    testWidgets(
      'a duplicate is explained without anything about another family',
      (tester) async {
        backend.on(
          'POST',
          _children,
          FakeResponse.problem(409, 'already_exists'),
        );
        await open(tester, ParentChildrenPaths.register);
        await tester.enterText(
          find.widgetWithText(TextField, l10n.registerChildFirstName),
          'Sample',
        );
        await _pickFirstOfMonth(tester, l10n.registerChildDateOfBirth);
        await _choose(
          tester,
          l10n.registerChildRelationship,
          l10n.relationshipFather,
        );
        await tester.tap(find.text(l10n.registerChildReview));
        await settle(tester);
        await tester.tap(find.text(l10n.registerChildConfirm));
        await settle(tester);

        expect(find.text(l10n.registerChildDuplicate), findsOneWidget);
        // Back to the form, which can be corrected.
        expect(find.text(l10n.registerChildReview), findsOneWidget);
      },
    );
  });

  group('child profile', () {
    testWidgets('details, the link and its permissions, the care team', (
      tester,
    ) async {
      backend.on(
        'GET',
        _child(sampleChildOneId),
        FakeResponse.json(
          200,
          childProfileBody(
            permissions: <String, Object?>{
              ...allFlags,
              'canManageBilling': false,
            },
          ),
        ),
      );
      await open(tester, ParentChildrenPaths.child(sampleChildOneId));

      expect(find.text('Sample Child One'), findsOneWidget);
      expect(find.text('12 Apr 2019'), findsOneWidget);
      expect(find.text('CIM-SAMPLE-0001'), findsOneWidget);
      expect(find.text('Sample branch'), findsOneWidget);
      expect(find.text('Sample Speech Therapist'), findsOneWidget);
      expect(find.text('Sample Other Guardian'), findsOneWidget);
      // Each permission on its own line: three granted, billing not.
      expect(find.text(l10n.valueNo), findsOneWidget);
      // No contact details of the care team or the other guardian.
      expect(find.textContaining('@'), findsNothing);
      expect(find.textContaining('+1555'), findsNothing);
    });

    testWidgets('another family\'s child is simply not found', (tester) async {
      backend.on(
        'GET',
        _child(sampleChildTwoId),
        FakeResponse.problem(404, 'not_found'),
      );
      await open(tester, ParentChildrenPaths.child(sampleChildTwoId));
      expect(find.byType(NotFoundState), findsOneWidget);
      expect(find.textContaining('Sample Child'), findsNothing);
    });

    testWidgets(
      'switching to another child shows nothing of the previous one',
      (tester) async {
        final second = Completer<void>();
        addTearDown(() {
          if (!second.isCompleted) {
            second.complete();
          }
        });
        backend
          ..on(
            'GET',
            _child(sampleChildOneId),
            FakeResponse.json(200, childProfileBody()),
          )
          ..on(
            'GET',
            _child(sampleChildTwoId),
            FakeResponse.json(
              200,
              childProfileBody(id: sampleChildTwoId, name: 'Sample Child Two'),
              gate: second.future,
            ),
          );
        setWindowSize(tester, const Size(800, 3000));
        final router = await pumpRouterApp(
          tester,
          session: parentSession,
          location: ParentChildrenPaths.child(sampleChildOneId),
          api: backend,
        );
        expect(find.text('Sample Child One'), findsOneWidget);

        router.go(ParentChildrenPaths.child(sampleChildTwoId));
        await tester.pump();
        await tester.pump();
        expect(find.text('Sample Child One'), findsNothing);
        expect(find.byType(LoadingSkeleton), findsOneWidget);

        second.complete();
        await settle(tester);
        expect(find.text('Sample Child Two'), findsOneWidget);
      },
    );
  });

  group('care team', () {
    testWidgets('from the clinic\'s assignments, without contact details', (
      tester,
    ) async {
      backend
        ..on('GET', _children, FakeResponse.json(200, childListBody()))
        ..on(
          'GET',
          _careTeam(sampleChildOneId),
          FakeResponse.json(200, careTeamBody()),
        )
        ..on(
          'GET',
          _careTeam(sampleChildOneId),
          FakeResponse.json(200, careTeamBody(empty: true)),
        );
      await open(tester, ParentChildrenPaths.careTeam);

      // One verified child: no choice to make, and the others are not offered.
      expect(find.text(l10n.careTeamChild), findsNothing);
      expect(
        _onPage<CareTeamPage>(find.text('Sample Speech Therapist')),
        findsOneWidget,
      );
      expect(find.textContaining('@'), findsNothing);
      expect(find.textContaining('+1555'), findsNothing);
      // Booking and messages open from here once they exist (M05, M07).
      for (final label in <String>[
        l10n.careTeamBookLater,
        l10n.careTeamMessageLater,
      ]) {
        final button = tester.widget<OutlinedButton>(
          find.widgetWithText(OutlinedButton, label),
        );
        expect(button.onPressed, isNull, reason: label);
      }

      // After the clinic ends or transfers an assignment, refreshing shows the new team.
      await tester.tap(find.text(l10n.actionRefresh));
      await settle(tester);
      expect(
        backend.requestsTo('GET', _careTeam(sampleChildOneId)),
        hasLength(2),
      );
      expect(find.text(l10n.careTeamNone), findsOneWidget);
    });

    testWidgets('without a verified child, nothing to show', (tester) async {
      backend.on(
        'GET',
        _children,
        FakeResponse.json(
          200,
          childListBody(
            items: <Map<String, Object?>>[
              childItem(
                sampleChildThreeId,
                'Sample Child Three',
                linkStatus: 'pending',
              ),
            ],
          ),
        ),
      );
      await open(tester, ParentChildrenPaths.careTeam);
      expect(find.text(l10n.careTeamNoChildren), findsOneWidget);
      expect(backend.requestsTo('GET', _careTeam(sampleChildThreeId)), isEmpty);
    });
  });

  group('directory', () {
    testWidgets(
      'approved profiles, never contact details; booking comes later',
      (tester) async {
        backend
          ..on('GET', _filters, FakeResponse.json(200, directoryFiltersBody()))
          ..on('GET', _directory, FakeResponse.json(200, directoryPage()))
          ..on(
            'GET',
            '$_directory/$speechEmployeeId',
            FakeResponse.json(200, directoryEmployee()),
          );
        await open(tester, ParentChildrenPaths.directory);
        expect(
          _onPage<DirectoryPage>(find.text('Sample Speech Therapist')),
          findsOneWidget,
        );

        await tester.tap(find.text('Sample Speech Therapist'));
        await settle(tester);
        expect(find.text('Synthetic biography text.'), findsOneWidget);
        expect(find.text(l10n.directoryYears(years: 6)), findsOneWidget);
        expect(find.text('Sample degree in speech therapy'), findsOneWidget);
        expect(find.textContaining('@'), findsNothing);
        expect(find.textContaining('+1555'), findsNothing);
        final book = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, l10n.directoryBookLater),
        );
        expect(book.onPressed, isNull);
      },
    );

    testWidgets('a search is sent to the API, which does the filtering', (
      tester,
    ) async {
      backend
        ..on('GET', _filters, FakeResponse.json(200, directoryFiltersBody()))
        ..on('GET', _directory, FakeResponse.json(200, directoryPage()))
        ..on(
          'GET',
          _directory,
          FakeResponse.json(200, directoryPage(empty: true)),
        );
      await open(tester, ParentChildrenPaths.directory);
      await tester.enterText(
        find.widgetWithText(TextField, l10n.directorySearch),
        'nobody',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(backend.requestsTo('GET', _directory).last.query['q'], 'nobody');
      expect(find.text(l10n.directoryEmpty), findsOneWidget);
    });
  });

  group('a profile returns to where it was opened', () {
    // From the care team or a child's profile, the back link (and Android's back button) leads
    // back there, not to the directory the parent did not open (found on a phone, M04).
    for (final (from, location, backLabel, backTo)
        in <(String, String, String, String)>[
          (
            'care team',
            ParentChildrenPaths.careTeam,
            l10n.navCareTeam,
            ParentChildrenPaths.careTeam,
          ),
          (
            'child profile',
            ParentChildrenPaths.child(sampleChildOneId),
            l10n.childProfileTitle,
            ParentChildrenPaths.child(sampleChildOneId),
          ),
          (
            'directory',
            ParentChildrenPaths.directory,
            l10n.navDirectory,
            ParentChildrenPaths.directory,
          ),
        ]) {
      testWidgets('from the $from', (tester) async {
        backend
          ..on('GET', _children, FakeResponse.json(200, childListBody()))
          ..on(
            'GET',
            _child(sampleChildOneId),
            FakeResponse.json(200, childProfileBody()),
          )
          ..on(
            'GET',
            _careTeam(sampleChildOneId),
            FakeResponse.json(200, careTeamBody()),
          )
          ..on('GET', _filters, FakeResponse.json(200, directoryFiltersBody()))
          ..on('GET', _directory, FakeResponse.json(200, directoryPage()))
          ..on(
            'GET',
            '$_directory/$speechEmployeeId',
            FakeResponse.json(200, directoryEmployee()),
          );
        setWindowSize(tester, const Size(800, 3000));
        final router = await pumpRouterApp(
          tester,
          session: parentSession,
          location: location,
          api: backend,
        );
        await settle(tester);

        await tester.tap(find.text('Sample Speech Therapist'));
        await settle(tester);
        expect(find.text('Synthetic biography text.'), findsOneWidget);
        final back = _onPage<DirectoryProfilePage>(find.text(backLabel));
        expect(back, findsOneWidget);

        await tester.tap(back);
        await settle(tester);
        expect(currentLocation(router), backTo);

        // Android's back button closes the profile the same way.
        await tester.tap(find.text('Sample Speech Therapist'));
        await settle(tester);
        expect(find.text('Synthetic biography text.'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(currentLocation(router), backTo);
      });
    }
  });

  testWidgets('the home page leads to the children', (tester) async {
    final api = sampleBackend()
      ..on('GET', _children, FakeResponse.json(200, childListBody()));
    setWindowSize(tester, const Size(800, 3000));
    final router = await pumpRouterApp(
      tester,
      session: parentSession,
      location: AppPaths.parentHome,
      api: api,
    );
    await tester.tap(find.widgetWithText(TextButton, l10n.childrenTitle));
    await settle(tester);
    expect(currentLocation(router), AppPaths.parentChildren);
  });
}
