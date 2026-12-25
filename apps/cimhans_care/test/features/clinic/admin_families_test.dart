import 'dart:async';

import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/clinic/admin_guardians.dart';
import 'package:cimhans_care/features/clinic/admin_patients.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/clinic_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/test_app.dart';

// Patients, guardian verification and parent accounts for the clinic's staff (ADM-03, M04-B)
// against the fake API. Administrative details only; the API enforces every rule again.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

const String _patients = '$v1/admin/patients';
const String _links = '$v1/admin/guardian-links';
const String _parents = '$v1/admin/parents';

Finder _inDialog(Finder matching) =>
    find.descendant(of: find.byType(AlertDialog), matching: matching);

Future<void> _pickFirstOfMonth(WidgetTester tester, String fieldLabel) async {
  await tester.tap(find.text(fieldLabel));
  await settle(tester);
  await tester.tap(find.text('1').last);
  await tester.tap(find.text('OK'));
  await settle(tester);
}

Future<void> _choose(WidgetTester tester, String field, String option) async {
  await tester.tap(find.text(field).last);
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

  Future<GoRouter> open(
    WidgetTester tester,
    String location, {
    Session session = frontDeskSession,
  }) async {
    setWindowSize(tester, const Size(800, 3200));
    final router = await pumpRouterApp(
      tester,
      session: session,
      location: location,
      api: backend,
    );
    await settle(tester);
    return router;
  }

  group('patients', () {
    testWidgets('the list, with registration for the front desk', (
      tester,
    ) async {
      backend.on('GET', _patients, FakeResponse.json(200, adminPatientPage()));
      await open(tester, AdminPatientsPaths.list);
      expect(find.text('Sample Child One'), findsOneWidget);
      expect(
        find.text(l10n.adminPatientNoNumber, findRichText: true),
        findsNothing,
      );
      expect(
        find.text('${l10n.adminPatientNoNumber} · 12 Apr 2019'),
        findsOneWidget,
      );
      expect(
        find.text(l10n.adminPatientGuardianCounts(verified: 1, pending: 0)),
        findsNWidgets(2),
      );
      expect(find.text(l10n.adminPatientsRegister), findsOneWidget);
    });

    testWidgets('billing staff see the list but change nothing', (
      tester,
    ) async {
      backend
        ..on('GET', _patients, FakeResponse.json(200, adminPatientPage()))
        ..on(
          'GET',
          '$_patients/$sampleChildThreeId',
          FakeResponse.json(200, adminPatientBody()),
        );
      final router = await open(
        tester,
        AdminPatientsPaths.list,
        session: billingSession,
      );
      expect(find.text(l10n.adminPatientsRegister), findsNothing);
      // Registration is not reachable by its address either.
      router.go(AdminPatientsPaths.create);
      await settle(tester);
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        AdminPatientsPaths.list,
      );

      router.go(AdminPatientsPaths.patient(sampleChildThreeId));
      await settle(tester);
      expect(find.text(l10n.patientActivate), findsNothing);
      expect(find.text(l10n.adminPatientEdit), findsNothing);
      expect(find.text(l10n.adminGuardianLinkAdd), findsNothing);
    });

    testWidgets(
      'roles without patient access get an explanation, not a request',
      (tester) async {
        await open(tester, AdminPatientsPaths.list, session: superAdminSession);
        expect(find.text(l10n.adminPatientsNotInRole), findsOneWidget);
        expect(backend.requestsTo('GET', _patients), isEmpty);
      },
    );

    testWidgets('registration checks the form, then opens the new patient', (
      tester,
    ) async {
      backend
        ..on(
          'POST',
          _patients,
          FakeResponse.json(201, adminPatientBody(withLink: false)),
        )
        ..on(
          'GET',
          '$_patients/$sampleChildThreeId',
          FakeResponse.json(200, adminPatientBody(withLink: false)),
        );
      final router = await open(tester, AdminPatientsPaths.create);
      await tester.tap(
        find.widgetWithText(FilledButton, l10n.adminPatientsRegister),
      );
      await settle(tester);
      expect(find.text(l10n.registerChildFirstNameError), findsOneWidget);
      expect(backend.requestsTo('POST', _patients), isEmpty);

      await tester.enterText(
        find.widgetWithText(TextField, l10n.registerChildFirstName),
        'Sample',
      );
      await _pickFirstOfMonth(tester, l10n.registerChildDateOfBirth);
      await tester.tap(
        find.widgetWithText(FilledButton, l10n.adminPatientsRegister),
      );
      await settle(tester);
      final sent = backend.requestsTo('POST', _patients).single.body! as Map;
      expect(sent['firstName'], 'Sample');
      expect(sent['dateOfBirth'], '2026-12-01');
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        AdminPatientsPaths.patient(sampleChildThreeId),
      );
      expect(find.text(l10n.adminPatientNoLinks), findsOneWidget);
    });

    testWidgets('activation needs a verified guardian, and says so', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          '$_patients/$sampleChildThreeId',
          FakeResponse.json(200, adminPatientBody()),
        )
        ..on(
          'POST',
          '$_patients/$sampleChildThreeId/activate',
          FakeResponse.problem(409, 'verified_guardian_required'),
        );
      await open(tester, AdminPatientsPaths.patient(sampleChildThreeId));
      // A prospective patient can be activated or archived; nothing is ever deleted.
      expect(find.text(l10n.patientActivate), findsOneWidget);
      expect(find.text(l10n.patientArchive), findsOneWidget);
      expect(find.text(l10n.patientDischarge), findsNothing);
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.patientActivate),
      );
      await settle(tester);
      await tester.tap(
        _inDialog(find.widgetWithText(FilledButton, l10n.patientActivate)),
      );
      await settle(tester);
      expect(find.text(l10n.problemVerifiedGuardianRequired), findsOneWidget);
      expect(
        backend.requestsTo('GET', '$_patients/$sampleChildThreeId'),
        hasLength(1),
      );
    });

    testWidgets('an active patient with assignments is not discharged', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          '$_patients/$sampleChildThreeId',
          FakeResponse.json(
            200,
            adminPatientBody(status: 'active', withAssignment: true),
          ),
        )
        ..on(
          'POST',
          '$_patients/$sampleChildThreeId/discharge',
          FakeResponse.problem(409, 'active_assignments'),
        );
      await open(tester, AdminPatientsPaths.patient(sampleChildThreeId));
      expect(find.text('Sample Speech Therapist'), findsOneWidget);
      expect(find.text(l10n.patientHold), findsOneWidget);
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.patientDischarge),
      );
      await settle(tester);
      await tester.tap(
        _inDialog(find.widgetWithText(FilledButton, l10n.patientDischarge)),
      );
      await settle(tester);
      expect(find.text(l10n.problemActiveAssignments), findsOneWidget);
    });

    testWidgets('an archived patient keeps the record and offers no changes', (
      tester,
    ) async {
      backend.on(
        'GET',
        '$_patients/$sampleChildThreeId',
        FakeResponse.json(200, adminPatientBody(status: 'archived')),
      );
      await open(tester, AdminPatientsPaths.patient(sampleChildThreeId));
      expect(find.text(l10n.patientStatusArchived), findsWidgets);
      for (final label in <String>[
        l10n.adminPatientEdit,
        l10n.patientReadmit,
        l10n.patientArchive,
        l10n.adminGuardianLinkAdd,
      ]) {
        expect(find.text(label), findsNothing, reason: label);
      }
    });

    testWidgets(
      'editing sends the version it read, and clears emptied fields',
      (tester) async {
        backend
          ..on(
            'GET',
            '$_patients/$sampleChildThreeId',
            FakeResponse.json(200, adminPatientBody()),
          )
          ..on(
            'PATCH',
            '$_patients/$sampleChildThreeId',
            FakeResponse.json(200, adminPatientBody(version: 4)),
          );
        await open(tester, AdminPatientsPaths.patient(sampleChildThreeId));
        await tester.tap(
          find.widgetWithText(OutlinedButton, l10n.adminPatientEdit),
        );
        await settle(tester);
        await tester.enterText(
          _inDialog(
            find.widgetWithText(TextField, l10n.registerChildFirstName),
          ),
          'Samplename',
        );
        await tester.tap(
          _inDialog(find.widgetWithText(FilledButton, l10n.actionSave)),
        );
        await settle(tester);
        final request = backend
            .requestsTo('PATCH', '$_patients/$sampleChildThreeId')
            .single;
        expect(request.ifMatch, '"3"');
        final sent = request.body! as Map;
        expect(sent['firstName'], 'Samplename');
        expect(sent.containsKey('lastName'), isTrue);
        expect(sent['lastName'], isNull);
        expect(find.byType(AlertDialog), findsNothing);
        expect(
          backend.requestsTo('GET', '$_patients/$sampleChildThreeId'),
          hasLength(2),
        );
      },
    );

    testWidgets('a changed record is reported, not overwritten', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          '$_patients/$sampleChildThreeId',
          FakeResponse.json(200, adminPatientBody()),
        )
        ..on(
          'PATCH',
          '$_patients/$sampleChildThreeId',
          FakeResponse.problem(412, 'precondition_failed'),
        );
      await open(tester, AdminPatientsPaths.patient(sampleChildThreeId));
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.adminPatientEdit),
      );
      await settle(tester);
      await tester.tap(
        _inDialog(find.widgetWithText(FilledButton, l10n.actionSave)),
      );
      await settle(tester);
      expect(_inDialog(find.text(l10n.problemStale)), findsOneWidget);
    });

    testWidgets(
      'a guardian is linked by the exact email of an existing account',
      (tester) async {
        backend
          ..on(
            'GET',
            '$_patients/$sampleChildThreeId',
            FakeResponse.json(200, adminPatientBody(withLink: false)),
          )
          ..on(
            'POST',
            '$_patients/$sampleChildThreeId/guardian-links',
            FakeResponse.problem(422, 'invalid_reference'),
          )
          ..on(
            'POST',
            '$_patients/$sampleChildThreeId/guardian-links',
            FakeResponse.json(201, guardianLinkBody()),
          );
        await open(tester, AdminPatientsPaths.patient(sampleChildThreeId));
        await tester.tap(
          find.widgetWithText(TextButton, l10n.adminGuardianLinkAdd),
        );
        await settle(tester);

        await tester.tap(
          _inDialog(
            find.widgetWithText(FilledButton, l10n.adminGuardianLinkAdd),
          ),
        );
        await settle(tester);
        expect(find.text(l10n.adminGuardianLinkFormError), findsOneWidget);

        await tester.enterText(
          _inDialog(
            find.widgetWithText(TextField, l10n.adminGuardianLinkEmail),
          ),
          'sample.parent@example.com',
        );
        // The parent's relationship, in words for staff (not the parent's "Your ...").
        expect(find.text('Relationship to the child'), findsOneWidget);
        expect(find.text('Your relationship to the child'), findsNothing);
        await _choose(
          tester,
          l10n.guardianRelationship,
          l10n.relationshipMother,
        );
        await tester.tap(
          _inDialog(
            find.widgetWithText(FilledButton, l10n.adminGuardianLinkAdd),
          ),
        );
        await settle(tester);
        // No account with that email: said plainly, nothing else revealed.
        expect(find.text(l10n.adminGuardianLinkNoAccount), findsOneWidget);

        await tester.tap(
          _inDialog(
            find.widgetWithText(FilledButton, l10n.adminGuardianLinkAdd),
          ),
        );
        await settle(tester);
        final sent =
            backend
                    .requestsTo(
                      'POST',
                      '$_patients/$sampleChildThreeId/guardian-links',
                    )
                    .last
                    .body!
                as Map;
        expect(sent, <String, Object?>{
          'parentEmail': 'sample.parent@example.com',
          'relationship': 'mother',
        });
        expect(find.byType(AlertDialog), findsNothing);
      },
    );
  });

  group('guardian verification', () {
    testWidgets('the queue opens on links waiting for a decision', (
      tester,
    ) async {
      backend
        ..on('GET', _links, FakeResponse.json(200, guardianLinkPage()))
        ..on(
          'GET',
          '$_links/$pendingLinkId',
          FakeResponse.json(200, guardianLinkDetail()),
        );
      await open(tester, AdminGuardiansPaths.queue);
      expect(
        backend.requestsTo('GET', _links).single.query['status'],
        'pending',
      );
      expect(
        find.text(
          l10n.guardianLinkTitle(
            parent: 'Sample Parent',
            patient: 'Sample Child Three',
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.text(l10n.guardianRequestedByParent(date: '20 Dec 2026')),
      );
      await settle(tester);
      expect(find.text(l10n.guardianLinkHeading), findsOneWidget);
      // The history names who did what.
      expect(
        find.text(
          l10n.guardianEventBy(
            event: l10n.linkEventRegistered,
            name: 'Sample Parent',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('verifying needs a method and a note, and sends each flag', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          '$_links/$pendingLinkId',
          FakeResponse.json(
            200,
            guardianLinkDetail(
              relationshipNote: 'Synthetic note by the parent.',
            ),
          ),
        )
        // After the decision the page reads the link again.
        ..on(
          'GET',
          '$_links/$pendingLinkId',
          FakeResponse.json(
            200,
            guardianLinkDetail(status: 'verified', version: 2),
          ),
        )
        ..on(
          'POST',
          '$_links/$pendingLinkId/verify',
          FakeResponse.json(
            200,
            guardianLinkDetail(status: 'verified', version: 2),
          ),
        );
      await open(tester, AdminGuardiansPaths.link(pendingLinkId));
      expect(find.text('sample.parent@example.com'), findsOneWidget);
      // The relationship in words for staff, not the parent's own "Your relationship ...", and
      // the parent's note without the form's "(optional)" (found on a phone, M04).
      expect(find.text('Relationship to the child'), findsOneWidget);
      expect(find.text('Your relationship to the child'), findsNothing);
      expect(find.text('About the relationship'), findsOneWidget);
      expect(find.text('Synthetic note by the parent.'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, l10n.guardianVerify));
      await settle(tester);
      expect(find.text(l10n.guardianVerifyMethodError), findsOneWidget);
      expect(find.text(l10n.reasonLength(min: 5, max: 500)), findsOneWidget);
      expect(
        backend.requestsTo('POST', '$_links/$pendingLinkId/verify'),
        isEmpty,
      );

      await _choose(
        tester,
        l10n.guardianVerifyMethod,
        l10n.verifyMethodDocuments,
      );
      await tester.enterText(
        find.widgetWithText(TextField, l10n.guardianVerifyNote),
        'Synthetic: documents seen at the desk.',
      );
      // Billing stays with the other guardian.
      await tester.tap(
        find.widgetWithText(SwitchListTile, l10n.guardianFlagBilling),
      );
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, l10n.guardianVerify));
      await settle(tester);
      await tester.tap(
        _inDialog(find.widgetWithText(FilledButton, l10n.guardianVerify)),
      );
      await settle(tester);

      final sent =
          backend
                  .requestsTo('POST', '$_links/$pendingLinkId/verify')
                  .single
                  .body!
              as Map;
      expect(sent, <String, Object?>{
        'method': 'in_person_documents',
        'note': 'Synthetic: documents seen at the desk.',
        'isPrimary': true,
        'canBook': true,
        'canViewClinicalReports': true,
        'canMessage': true,
        'canManageBilling': false,
      });
      // The verified link now offers its permissions and revocation.
      expect(find.text(l10n.guardianPermissionsIntro), findsOneWidget);
    });

    testWidgets(
      'after a decision, the queue beneath and a patient in another tab load again',
      (tester) async {
        backend
          // The queue beneath the link: waiting, then empty once decided.
          ..on('GET', _links, FakeResponse.json(200, guardianLinkPage()))
          ..on(
            'GET',
            _links,
            FakeResponse.json(200, guardianLinkPage(empty: true)),
          )
          ..on(
            'GET',
            '$_links/$pendingLinkId',
            FakeResponse.json(200, guardianLinkDetail()),
          )
          ..on(
            'GET',
            '$_links/$pendingLinkId',
            FakeResponse.json(
              200,
              guardianLinkDetail(status: 'verified', version: 2),
            ),
          )
          ..on(
            'POST',
            '$_links/$pendingLinkId/verify',
            FakeResponse.json(
              200,
              guardianLinkDetail(status: 'verified', version: 2),
            ),
          )
          ..on(
            'GET',
            '$_patients/$sampleChildThreeId',
            FakeResponse.json(200, adminPatientBody()),
          );
        // The patient first, in the Patients tab; then the link, in the More tab.
        final router = await open(
          tester,
          AdminPatientsPaths.patient(sampleChildThreeId),
        );
        router.go(AdminGuardiansPaths.link(pendingLinkId));
        await settle(tester);
        expect(
          backend.requestsTo('GET', '$_patients/$sampleChildThreeId'),
          hasLength(1),
        );
        expect(backend.requestsTo('GET', _links), hasLength(1));

        await _choose(
          tester,
          l10n.guardianVerifyMethod,
          l10n.verifyMethodDocuments,
        );
        await tester.enterText(
          find.widgetWithText(TextField, l10n.guardianVerifyNote),
          'Synthetic: documents seen at the desk.',
        );
        await tester.tap(
          find.widgetWithText(FilledButton, l10n.guardianVerify),
        );
        await settle(tester);
        await tester.tap(
          _inDialog(find.widgetWithText(FilledButton, l10n.guardianVerify)),
        );
        await settle(tester);

        // The page in use read the link once more, as it always did; the others loaded again.
        expect(
          backend.requestsTo('GET', '$_links/$pendingLinkId'),
          hasLength(2),
        );
        expect(backend.requestsTo('GET', _links), hasLength(2));
        expect(
          backend.requestsTo('GET', '$_patients/$sampleChildThreeId'),
          hasLength(2),
        );

        router.go(AdminGuardiansPaths.queue);
        await settle(tester);
        expect(find.text(l10n.guardianQueueEmpty), findsOneWidget);
        expect(backend.requestsTo('GET', _links), hasLength(2));
      },
    );

    testWidgets('rejecting asks for a reason of at least five characters', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          '$_links/$pendingLinkId',
          FakeResponse.json(200, guardianLinkDetail()),
        )
        ..on(
          'POST',
          '$_links/$pendingLinkId/reject',
          FakeResponse.json(
            200,
            guardianLinkDetail(status: 'rejected', version: 2),
          ),
        );
      await open(tester, AdminGuardiansPaths.link(pendingLinkId));
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.guardianReject),
      );
      await settle(tester);
      await tester.enterText(_inDialog(find.byType(TextField)), 'No');
      await tester.tap(
        _inDialog(find.widgetWithText(FilledButton, l10n.guardianReject)),
      );
      await settle(tester);
      expect(
        _inDialog(find.text(l10n.reasonLength(min: 5, max: 500))),
        findsOneWidget,
      );
      await tester.enterText(
        _inDialog(find.byType(TextField)),
        'Synthetic: documents did not match.',
      );
      await tester.tap(
        _inDialog(find.widgetWithText(FilledButton, l10n.guardianReject)),
      );
      await settle(tester);
      expect(
        backend.requestsTo('POST', '$_links/$pendingLinkId/reject').single.body,
        <String, Object?>{'reason': 'Synthetic: documents did not match.'},
      );
    });

    testWidgets(
      'a verified link: permissions with its version, and revocation',
      (tester) async {
        backend
          ..on(
            'GET',
            '$_links/$verifiedLinkId',
            FakeResponse.json(
              200,
              guardianLinkDetail(
                id: verifiedLinkId,
                status: 'verified',
                version: 5,
              ),
            ),
          )
          ..on(
            'PATCH',
            '$_links/$verifiedLinkId',
            FakeResponse.json(
              200,
              guardianLinkDetail(
                id: verifiedLinkId,
                status: 'verified',
                version: 6,
              ),
            ),
          )
          ..on(
            'POST',
            '$_links/$verifiedLinkId/revoke',
            FakeResponse.json(
              200,
              guardianLinkDetail(
                id: verifiedLinkId,
                status: 'revoked',
                version: 7,
              ),
            ),
          );
        await open(tester, AdminGuardiansPaths.link(verifiedLinkId));
        expect(
          find.text(
            l10n.guardianVerifiedBy(
              method: l10n.verifyMethodDocuments,
              name: 'Sample Front Desk',
              date: '21 Dec 2026',
            ),
          ),
          findsOneWidget,
        );
        await tester.tap(
          find.widgetWithText(SwitchListTile, l10n.guardianFlagMessage),
        );
        await settle(tester);
        await tester.tap(find.widgetWithText(FilledButton, l10n.actionSave));
        await settle(tester);
        final update = backend
            .requestsTo('PATCH', '$_links/$verifiedLinkId')
            .single;
        expect(update.ifMatch, '"5"');
        expect((update.body! as Map)['canMessage'], isFalse);
        expect((update.body! as Map)['canBook'], isTrue);

        await tester.tap(
          find.widgetWithText(OutlinedButton, l10n.guardianRevoke),
        );
        await settle(tester);
        await tester.enterText(
          _inDialog(find.byType(TextField)),
          'Synthetic: court order received.',
        );
        await tester.tap(
          _inDialog(find.widgetWithText(FilledButton, l10n.guardianRevoke)),
        );
        await settle(tester);
        expect(
          backend
              .requestsTo('POST', '$_links/$verifiedLinkId/revoke')
              .single
              .body,
          <String, Object?>{'reason': 'Synthetic: court order received.'},
        );
      },
    );
  });

  group('parent accounts', () {
    testWidgets('suspend and deactivate, each confirmed', (tester) async {
      backend
        ..on(
          'GET',
          _parents,
          FakeResponse.json(200, <String, Object?>{
            'items': <Object?>[parentSummary()],
            'nextCursor': null,
          }),
        )
        ..on(
          'GET',
          '$_parents/$parentUserId',
          FakeResponse.json(200, parentAccountBody()),
        )
        ..on(
          'POST',
          '$_parents/$parentUserId/suspend',
          FakeResponse.json(200, parentAccountBody(status: 'suspended')),
        )
        ..on(
          'POST',
          '$_parents/$parentUserId/deactivate',
          FakeResponse.problem(401, 'reauthentication_required'),
        );
      await open(
        tester,
        AdminGuardiansPaths.parents,
        session: clinicAdminSession,
      );
      expect(
        find.text(l10n.parentLinkCounts(verified: 1, pending: 1)),
        findsOneWidget,
      );
      await tester.tap(find.text('Sample Parent'));
      await settle(tester);
      expect(find.text('Sample Child Three'), findsOneWidget);

      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.accountSuspend),
      );
      await settle(tester);
      await tester.tap(
        _inDialog(find.widgetWithText(FilledButton, l10n.accountSuspend)),
      );
      await settle(tester);
      expect(
        backend.requestsTo('POST', '$_parents/$parentUserId/suspend'),
        hasLength(1),
      );

      // Deactivation needs a reason and a recent sign-in.
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.accountDeactivate),
      );
      await settle(tester);
      await tester.enterText(
        _inDialog(find.byType(TextField)),
        'Synthetic: account requested to close.',
      );
      await tester.tap(
        _inDialog(find.widgetWithText(FilledButton, l10n.accountDeactivate)),
      );
      await settle(tester);
      expect(find.text(l10n.stepUpTitle), findsOneWidget);
    });

    testWidgets('a suspended parent can be reactivated; a deactivated one not', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          '$_parents/$parentUserId',
          FakeResponse.json(200, parentAccountBody(status: 'suspended')),
        )
        ..on(
          'GET',
          '$_parents/$otherParentUserId',
          FakeResponse.json(200, parentAccountBody(status: 'deactivated')),
        );
      final router = await open(
        tester,
        AdminGuardiansPaths.parent(parentUserId),
        session: clinicAdminSession,
      );
      expect(
        find.widgetWithText(OutlinedButton, l10n.accountReactivate),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(OutlinedButton, l10n.accountSuspend),
        findsNothing,
      );

      router.go(AdminGuardiansPaths.parent(otherParentUserId));
      await settle(tester);
      // The status and the date it took effect remain; nothing can be changed.
      expect(find.text(l10n.parentDeactivated), findsNWidgets(2));
      expect(find.text('22 Dec 2026'), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNothing);
    });

    testWidgets('the front desk has no parent accounts section', (
      tester,
    ) async {
      final router = await open(tester, AdminGuardiansPaths.parents);
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        '/admin/more',
      );
      expect(backend.requestsTo('GET', _parents), isEmpty);
    });
  });

  testWidgets('loading shows a placeholder, not an empty list', (tester) async {
    final answer = Completer<void>();
    backend.on(
      'GET',
      _patients,
      FakeResponse.json(
        200,
        adminPatientPage(empty: true),
        gate: answer.future,
      ),
    );
    await open(tester, AdminPatientsPaths.list);
    expect(find.byType(LoadingSkeleton), findsOneWidget);
    expect(find.text(l10n.adminPatientsEmpty), findsNothing);
    answer.complete();
    await settle(tester);
    expect(find.byType(LoadingSkeleton), findsNothing);
    expect(find.text(l10n.adminPatientsEmpty), findsOneWidget);
  });
}
