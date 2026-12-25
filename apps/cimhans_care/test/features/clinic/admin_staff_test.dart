import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/clinic/admin_allocation.dart';
import 'package:cimhans_care/features/clinic/admin_employees.dart';
import 'package:cimhans_care/features/clinic/admin_patients.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/clinic_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/test_app.dart';

// Employees, profile changes, invitations and allocation for the clinic's admins (ADM-01,
// ADM-02, ADM-05; M04-A and M04-C) against the fake API. The API enforces every rule again.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

const String _employees = '$v1/admin/employees';
const String _speech = '$_employees/$speechEmployeeId';
const String _changes = '$v1/admin/profile-changes';
const String _invitations = '$v1/admin/invitations';
const String _assignments = '$v1/admin/assignments';
const String _therapists = '$v1/admin/therapists';
const String _services = '$v1/admin/services';
const String _credential = '00000000-0000-4000-8000-000000000901';

/// A clinic admin who also holds the super admin role (two roles of one admin account).
final SignedIn _adminWithSecurity = SignedIn(
  accountType: AccountType.admin,
  permissions: <String>{
    ...clinicAdminSession.permissions,
    ...superAdminSession.permissions,
  },
  fullName: 'Sample Clinic Admin',
  idleLockMinutes: 30,
);

Finder _inDialog(Finder matching) =>
    find.descendant(of: find.byType(AlertDialog), matching: matching);

Future<void> _choose(WidgetTester tester, String field, String option) async {
  await tester.tap(find.text(field).last);
  await settle(tester);
  await tester.tap(find.text(option).last);
  await settle(tester);
}

Future<void> _confirm(WidgetTester tester, String label) async {
  await tester.tap(_inDialog(find.widgetWithText(FilledButton, label)));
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
    SignedIn session = clinicAdminSession,
  }) async {
    setWindowSize(tester, const Size(800, 3600));
    final router = await pumpRouterApp(
      tester,
      session: session,
      location: location,
      api: backend,
    );
    await settle(tester);
    return router;
  }

  String location(GoRouter router) =>
      router.routerDelegate.currentConfiguration.uri.toString();

  group('employees', () {
    testWidgets('the list keeps clinical access apart from employment', (
      tester,
    ) async {
      backend.on('GET', _employees, FakeResponse.json(200, employeePage()));
      await open(tester, AdminEmployeesPaths.list);
      expect(
        find.text(
          <String>[
            l10n.accountStatusActive,
            l10n.clinicalAccessApproved,
            l10n.employeePublished,
            l10n.employeeChangeWaiting,
          ].join(' · '),
        ),
        findsOneWidget,
      );
      // Non-clinical staff have no clinical access state at all.
      expect(
        find.text(
          <String>[
            l10n.accountStatusActive,
            l10n.employeeNotPublished,
          ].join(' · '),
        ),
        findsOneWidget,
      );

      await _choose(tester, l10n.employeeCategory, l10n.categorySpeech);
      expect(
        backend.requestsTo('GET', _employees).last.query['category'],
        'speech_language_pathologist',
      );
    });

    testWidgets('a new employee needs a name, a designation and a category', (
      tester,
    ) async {
      backend
        ..on(
          'POST',
          _employees,
          FakeResponse.json(201, employeeBody(withAccount: false)),
        )
        ..on(
          'GET',
          _speech,
          FakeResponse.json(200, employeeBody(withAccount: false)),
        );
      final router = await open(tester, AdminEmployeesPaths.create);
      expect(find.text(l10n.employeeCreateIntro), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, l10n.employeesAdd));
      await settle(tester);
      expect(find.text(l10n.employeeFormIncomplete), findsOneWidget);
      expect(backend.requestsTo('POST', _employees), isEmpty);

      await tester.enterText(
        find.widgetWithText(TextField, l10n.profileName),
        'Sample New Therapist',
      );
      await tester.enterText(
        find.widgetWithText(TextField, l10n.profileDesignation),
        'Speech therapist',
      );
      await _choose(tester, l10n.employeeCategory, l10n.categorySpeech);
      await tester.tap(
        find.widgetWithText(SwitchListTile, l10n.employeeIsClinical),
      );
      await settle(tester);
      await tester.enterText(
        find.widgetWithText(TextField, l10n.profileExperienceYears),
        'many',
      );
      await tester.tap(find.widgetWithText(FilledButton, l10n.employeesAdd));
      await settle(tester);
      expect(find.text(l10n.employeeFormIncomplete), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, l10n.profileExperienceYears),
        '',
      );
      await tester.tap(find.widgetWithText(FilledButton, l10n.employeesAdd));
      await settle(tester);
      final sent = backend.requestsTo('POST', _employees).single.body! as Map;
      expect(sent, <String, Object?>{
        'fullName': 'Sample New Therapist',
        'designation': 'Speech therapist',
        'category': 'speech_language_pathologist',
        'isClinical': true,
        'languages': <String>['en'],
      });
      expect(location(router), AdminEmployeesPaths.employee(speechEmployeeId));
    });

    testWidgets('the detail page shows what the clinic manages', (
      tester,
    ) async {
      backend.on('GET', _speech, FakeResponse.json(200, employeeBody()));
      await open(tester, AdminEmployeesPaths.employee(speechEmployeeId));
      expect(find.text('Sample Speech Therapist'), findsOneWidget);
      expect(find.text('sample.therapist@example.com'), findsOneWidget);
      // Read-only rows without the form's "(optional)" (found on a phone, M04).
      expect(find.text('Employee code'), findsOneWidget);
      expect(find.text('Work phone'), findsOneWidget);
      expect(find.textContaining('(optional)'), findsNothing);
      expect(find.text(l10n.employeeClinicalAccessNote), findsOneWidget);
      expect(find.text('Sample speech therapy'), findsOneWidget);
      expect(find.text('Sample degree in speech therapy'), findsOneWidget);
      expect(find.text(l10n.credentialUnverified), findsOneWidget);
      // A clinic admin has roles.view only: no role buttons, and no deactivation.
      expect(find.text(l10n.employeeRolesManage), findsNothing);
      expect(find.text(l10n.accountDeactivate), findsNothing);
      expect(find.text(l10n.accountSuspend), findsOneWidget);
    });

    testWidgets('non-clinical staff have no clinical access section', (
      tester,
    ) async {
      backend.on(
        'GET',
        _speech,
        FakeResponse.json(
          200,
          employeeBody(isClinical: false, roles: <String>['front_desk']),
        ),
      );
      await open(tester, AdminEmployeesPaths.employee(speechEmployeeId));
      expect(find.text('Sample Front Desk'), findsOneWidget);
      expect(find.text(l10n.employeeClinicalAccessNote), findsNothing);
      expect(find.text(l10n.employeeNoServices), findsOneWidget);
    });

    testWidgets('editing sends the version it read and clears emptied fields', (
      tester,
    ) async {
      backend
        ..on('GET', _speech, FakeResponse.json(200, employeeBody()))
        ..on('PATCH', _speech, FakeResponse.json(200, employeeBody()));
      await open(tester, AdminEmployeesPaths.employee(speechEmployeeId));
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.adminPatientEdit),
      );
      await settle(tester);
      await tester.enterText(
        _inDialog(find.widgetWithText(TextField, l10n.employeeBio)),
        '',
      );
      await _confirm(tester, l10n.actionSave);
      final request = backend.requestsTo('PATCH', _speech).single;
      expect(request.ifMatch, '"2"');
      final sent = request.body! as Map;
      expect(sent.containsKey('bio'), isTrue);
      expect(sent['bio'], isNull);
      expect(sent['experienceYears'], 6);
      expect(sent['specializations'], <String>['Sample speech delay']);
      expect(find.byType(AlertDialog), findsNothing);
      expect(backend.requestsTo('GET', _speech), hasLength(2));
    });

    testWidgets('verifying a credential asks whether the directory shows it', (
      tester,
    ) async {
      backend
        ..on('GET', _speech, FakeResponse.json(200, employeeBody()))
        ..on(
          'POST',
          '$_speech/credentials/$_credential/verify',
          FakeResponse.json(200, employeeBody()),
        );
      await open(tester, AdminEmployeesPaths.employee(speechEmployeeId));
      await tester.tap(find.widgetWithText(TextButton, l10n.credentialVerify));
      await settle(tester);
      expect(
        find.text(
          l10n.credentialVerifyMessage(
            title: 'Sample degree in speech therapy',
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(
        _inDialog(
          find.widgetWithText(SwitchListTile, l10n.credentialShowInDirectory),
        ),
      );
      await settle(tester);
      await _confirm(tester, l10n.credentialVerify);
      expect(
        backend
            .requestsTo('POST', '$_speech/credentials/$_credential/verify')
            .single
            .body,
        <String, Object?>{'showInDirectory': false},
      );
    });

    testWidgets('unpublishing and suspending are each confirmed first', (
      tester,
    ) async {
      backend
        ..on('GET', _speech, FakeResponse.json(200, employeeBody()))
        ..on(
          'POST',
          '$_speech/directory/unpublish',
          FakeResponse.json(200, employeeBody()),
        )
        ..on(
          'POST',
          '$_speech/account/suspend',
          FakeResponse.problem(401, 'reauthentication_required'),
        );
      await open(tester, AdminEmployeesPaths.employee(speechEmployeeId));
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.employeeUnpublish),
      );
      await settle(tester);
      // Cancelling sends nothing.
      await tester.tap(_inDialog(find.text(l10n.actionCancel)));
      await settle(tester);
      expect(
        backend.requestsTo('POST', '$_speech/directory/unpublish'),
        isEmpty,
      );
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.employeeUnpublish),
      );
      await settle(tester);
      await _confirm(tester, l10n.employeeUnpublish);
      expect(
        backend.requestsTo('POST', '$_speech/directory/unpublish'),
        hasLength(1),
      );

      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.accountSuspend),
      );
      await settle(tester);
      await _confirm(tester, l10n.accountSuspend);
      // An older sign-in is asked to sign in again; nothing is changed.
      expect(find.text(l10n.stepUpTitle), findsOneWidget);
      expect(find.text(l10n.stepUpMessage), findsOneWidget);
    });

    testWidgets('roles and deactivation need the security permissions', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          _speech,
          FakeResponse.json(
            200,
            employeeBody(isClinical: false, roles: <String>['front_desk']),
          ),
        )
        ..on(
          'POST',
          '$v1/admin/users/$speechUserId/roles',
          const FakeResponse.json(201, <String, Object?>{
            'userId': speechUserId,
            'roles': <String>['front_desk', 'billing_officer'],
          }),
        )
        ..on(
          'POST',
          '$v1/admin/users/$speechUserId/deactivate',
          const FakeResponse.json(200, <String, Object?>{
            'userId': speechUserId,
            'status': 'deactivated',
          }),
        );
      await open(
        tester,
        AdminEmployeesPaths.employee(speechEmployeeId),
        session: _adminWithSecurity,
      );
      expect(find.text(l10n.employeeRolesManage), findsOneWidget);
      // Admin roles only: an admin account never receives a clinical role.
      expect(
        find.text(l10n.clinicalRoleGrantAction(role: l10n.roleTherapist)),
        findsNothing,
      );
      expect(
        find.text(l10n.clinicalRoleRemoveAction(role: l10n.roleFrontDesk)),
        findsOneWidget,
      );
      await tester.tap(
        find.text(l10n.clinicalRoleGrantAction(role: l10n.roleBillingOfficer)),
      );
      await settle(tester);
      await _confirm(tester, l10n.clinicalRoleGrant);
      expect(
        backend
            .requestsTo('POST', '$v1/admin/users/$speechUserId/roles')
            .single
            .body,
        <String, Object?>{'roleKey': 'billing_officer'},
      );
      // The change is effective at once: the page reads the employee again.
      expect(backend.requestsTo('GET', _speech), hasLength(2));

      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.accountDeactivate),
      );
      await settle(tester);
      await tester.enterText(
        _inDialog(find.byType(TextField)),
        'Synthetic: left the clinic.',
      );
      await _confirm(tester, l10n.accountDeactivate);
      expect(
        backend
            .requestsTo('POST', '$v1/admin/users/$speechUserId/deactivate')
            .single
            .body,
        <String, Object?>{'reason': 'Synthetic: left the clinic.'},
      );
    });

    testWidgets('an invitation shows its one-time link once', (tester) async {
      backend
        ..on(
          'GET',
          _speech,
          FakeResponse.json(200, employeeBody(withAccount: false)),
        )
        ..on(
          'GET',
          _speech,
          FakeResponse.json(
            200,
            employeeBody(
              withAccount: false,
              invitations: <Map<String, Object?>>[openInvitation()],
            ),
          ),
        )
        ..on(
          'POST',
          _invitations,
          FakeResponse.json(201, createdInvitationBody()),
        );
      await open(tester, AdminEmployeesPaths.employee(speechEmployeeId));
      expect(find.text(l10n.employeeNoAccountHelp), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, l10n.invitationSend));
      await settle(tester);
      await tester.enterText(
        _inDialog(find.widgetWithText(TextField, l10n.employeeWorkEmail)),
        'not-an-email',
      );
      await _confirm(tester, l10n.invitationSend);
      expect(find.text(l10n.invitationEmailError), findsOneWidget);
      expect(backend.requestsTo('POST', _invitations), isEmpty);

      await tester.enterText(
        _inDialog(find.widgetWithText(TextField, l10n.employeeWorkEmail)),
        'sample.therapist@example.com',
      );
      await _confirm(tester, l10n.invitationSend);
      expect(
        backend.requestsTo('POST', _invitations).single.body,
        <String, Object?>{
          'employeeProfileId': speechEmployeeId,
          'email': 'sample.therapist@example.com',
          'roleKey': 'therapist',
        },
      );
      expect(find.text(l10n.invitationCreatedTitle), findsOneWidget);
      expect(
        find.text(AppPaths.invitationWith('synthetic-invitation-token')),
        findsOneWidget,
      );
      await _confirm(tester, l10n.actionDone);
      // The link is not shown again; the open invitation can be revoked instead.
      expect(find.textContaining('synthetic-invitation-token'), findsNothing);
      expect(
        find.widgetWithText(FilledButton, l10n.invitationSend),
        findsNothing,
      );
      expect(
        find.widgetWithText(OutlinedButton, l10n.invitationRevokeAction),
        findsOneWidget,
      );
    });
  });

  group('profile changes', () {
    testWidgets('waiting changes show what would change', (tester) async {
      backend.on('GET', _changes, FakeResponse.json(200, profileChangePage()));
      await open(tester, AdminEmployeesPaths.profileChanges);
      expect(
        backend.requestsTo('GET', _changes).single.query['status'],
        'pending',
      );
      expect(find.text(l10n.directoryExperience), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      // Unchanged fields are left out.
      expect(find.text(l10n.employeeBio), findsNothing);
    });

    testWidgets('approving reloads the list', (tester) async {
      backend
        ..on('GET', _changes, FakeResponse.json(200, profileChangePage()))
        ..on(
          'GET',
          _changes,
          FakeResponse.json(200, profileChangePage(empty: true)),
        )
        ..on(
          'POST',
          '$_changes/$profileChangeId/approve',
          FakeResponse.json(200, profileChangeBody(status: 'approved')),
        );
      await open(tester, AdminEmployeesPaths.profileChanges);
      await tester.tap(
        find.widgetWithText(FilledButton, l10n.clinicalAccessApprove),
      );
      await settle(tester);
      expect(
        find.text(
          l10n.profileChangeApproveMessage(name: 'Sample Speech Therapist'),
        ),
        findsOneWidget,
      );
      await _confirm(tester, l10n.clinicalAccessApprove);
      expect(
        backend.requestsTo('POST', '$_changes/$profileChangeId/approve'),
        hasLength(1),
      );
      expect(find.text(l10n.profileChangesEmpty), findsOneWidget);
    });

    testWidgets('rejecting needs a note for the therapist', (tester) async {
      backend
        ..on('GET', _changes, FakeResponse.json(200, profileChangePage()))
        ..on(
          'POST',
          '$_changes/$profileChangeId/reject',
          FakeResponse.json(200, profileChangeBody(status: 'rejected')),
        );
      await open(tester, AdminEmployeesPaths.profileChanges);
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.guardianReject),
      );
      await settle(tester);
      await _confirm(tester, l10n.guardianReject);
      expect(
        _inDialog(find.text(l10n.reasonLength(min: 1, max: 500))),
        findsOneWidget,
      );
      await tester.enterText(
        _inDialog(find.byType(TextField)),
        'Please shorten the biography.',
      );
      await _confirm(tester, l10n.guardianReject);
      expect(
        backend
            .requestsTo('POST', '$_changes/$profileChangeId/reject')
            .single
            .body,
        <String, Object?>{'note': 'Please shorten the biography.'},
      );
    });
  });

  group('allocation', () {
    setUp(() {
      backend
        ..on('GET', _services, FakeResponse.json(200, adminServiceList()))
        ..on(
          'GET',
          _therapists,
          FakeResponse.json(200, allocatableTherapistPage()),
        );
    });

    testWidgets('active assignments, with end and transfer', (tester) async {
      backend
        ..on('GET', _assignments, FakeResponse.json(200, assignmentPage()))
        ..on(
          'POST',
          '$_assignments/$assignmentId/end',
          FakeResponse.json(200, assignmentBody(status: 'ended')),
        );
      await open(tester, AdminAllocationPaths.list);
      expect(
        backend.requestsTo('GET', _assignments).single.query['status'],
        'active',
      );
      expect(
        find.text(
          l10n.guardianLinkTitle(
            parent: 'Sample Speech Therapist',
            patient: 'Sample Child One',
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(OutlinedButton, l10n.assignmentEnd));
      await settle(tester);
      await tester.enterText(_inDialog(find.byType(TextField)), 'Done');
      await _confirm(tester, l10n.assignmentEnd);
      expect(
        _inDialog(find.text(l10n.reasonLength(min: 5, max: 500))),
        findsOneWidget,
      );
      await tester.enterText(
        _inDialog(find.byType(TextField)),
        'Synthetic: therapy goals met.',
      );
      await _confirm(tester, l10n.assignmentEnd);
      expect(
        backend
            .requestsTo('POST', '$_assignments/$assignmentId/end')
            .single
            .body,
        <String, Object?>{'reason': 'Synthetic: therapy goals met.'},
      );
      expect(backend.requestsTo('GET', _assignments), hasLength(2));
    });

    testWidgets('a transfer picks another therapist and gives a reason', (
      tester,
    ) async {
      backend
        ..on('GET', _assignments, FakeResponse.json(200, assignmentPage()))
        ..on(
          'POST',
          '$_assignments/$assignmentId/transfer',
          FakeResponse.json(200, <String, Object?>{
            'ended': assignmentBody(status: 'ended'),
            'created': assignmentBody(),
          }),
        );
      await open(tester, AdminAllocationPaths.list);
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.assignmentTransfer),
      );
      await settle(tester);
      // The current therapist is not offered.
      expect(_inDialog(find.text('Sample Speech Therapist')), findsNothing);
      expect(
        backend.requestsTo('GET', _therapists).single.query['serviceCode'],
        'speech_therapy',
      );
      await _confirm(tester, l10n.assignmentTransfer);
      expect(find.text(l10n.assignmentTransferError), findsOneWidget);

      await tester.tap(_inDialog(find.text('Sample Second Speech Therapist')));
      await settle(tester);
      expect(
        _inDialog(
          find.text(
            l10n.allocationSelected(name: 'Sample Second Speech Therapist'),
          ),
        ),
        findsOneWidget,
      );
      await tester.enterText(
        _inDialog(find.widgetWithText(TextField, l10n.reasonLabel)),
        'Synthetic: family asked for a change.',
      );
      await _confirm(tester, l10n.assignmentTransfer);
      expect(
        backend
            .requestsTo('POST', '$_assignments/$assignmentId/transfer')
            .single
            .body,
        <String, Object?>{
          'therapistProfileId': occupationalTherapistProfileId,
          'reason': 'Synthetic: family asked for a change.',
          'role': 'primary',
        },
      );
    });

    testWidgets('a new assignment from the patient page', (tester) async {
      backend
        ..on(
          'GET',
          '$v1/admin/patients/$sampleChildOneId',
          FakeResponse.json(
            200,
            adminPatientBody(id: sampleChildOneId, status: 'active'),
          ),
        )
        ..on('POST', _assignments, FakeResponse.json(201, assignmentBody()));
      final router = await open(
        tester,
        AdminPatientsPaths.patient(sampleChildOneId),
      );
      await tester.tap(find.text(l10n.allocationCreate));
      await settle(tester);
      // The form opens below the patient's page, for that patient only.
      expect(location(router), AdminPatientsPaths.allocate(sampleChildOneId));
      expect(find.text(l10n.allocationChangePatient), findsNothing);
      // Nothing asks to choose the patient here (found on a phone, M04).
      expect(find.text(l10n.allocationCreateIntroForPatient), findsOneWidget);
      expect(find.text(l10n.allocationCreateIntro), findsNothing);
      // The section's title is a heading of its own; the service drop-down, the only control
      // in its section, stays a button for screen readers (merged, it read as the heading).
      expect(
        tester.getSemantics(find.text(l10n.allocationStepService).first),
        isSemantics(isHeader: true, label: l10n.allocationStepService),
      );
      expect(
        tester.getSemantics(find.byType(DropdownButtonFormField<String?>)),
        isSemantics(isButton: true, isHeader: false),
      );
      // The therapist step appears only once a service is chosen.
      expect(find.text(l10n.allocationStepTherapist), findsNothing);
      await tester.tap(
        find.widgetWithText(FilledButton, l10n.allocationCreate),
      );
      await settle(tester);
      expect(find.text(l10n.allocationIncompleteForPatient), findsOneWidget);
      expect(find.text(l10n.allocationIncomplete), findsNothing);

      await _choose(tester, l10n.directoryService, 'Sample speech therapy');
      expect(find.text(l10n.allocationStepTherapist), findsOneWidget);
      await tester.tap(find.text('Sample Speech Therapist'));
      await settle(tester);
      // The summary names the patient the page was opened for.
      expect(
        find.text(
          l10n.allocationSummary(
            patient: 'Sample Child Three',
            therapist: 'Sample Speech Therapist',
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.widgetWithText(FilledButton, l10n.allocationCreate),
      );
      await settle(tester);
      expect(
        backend.requestsTo('POST', _assignments).single.body,
        <String, Object?>{
          'patientId': sampleChildOneId,
          'therapistProfileId': speechTherapistProfileId,
          'serviceCode': 'speech_therapy',
          'role': 'primary',
          'startsOn': '2026-12-23',
        },
      );
      expect(location(router), AdminPatientsPaths.patient(sampleChildOneId));
      // Nothing stays open in Allocation: its destination shows its own pages, not the form
      // with the values just sent (found on a phone, M04).
      await tester.tap(find.text(l10n.navMore));
      await settle(tester);
      expect(find.byType(AllocationCreatePage), findsNothing);
    });

    testWidgets('from Allocation, the form returns to its list', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          '$v1/admin/patients/$sampleChildOneId',
          FakeResponse.json(
            200,
            adminPatientBody(id: sampleChildOneId, status: 'active'),
          ),
        )
        ..on('GET', _assignments, FakeResponse.json(200, assignmentPage()))
        ..on('POST', _assignments, FakeResponse.json(201, assignmentBody()));
      final router = await open(
        tester,
        '${AdminAllocationPaths.create}?patientId=$sampleChildOneId',
      );
      // Here the patient can be changed, and the back link leads to the list.
      expect(find.text(l10n.allocationChangePatient), findsOneWidget);
      expect(find.text(l10n.allocationCreateIntro), findsOneWidget);
      expect(find.text(l10n.allocationCreateIntroForPatient), findsNothing);
      expect(
        find.descendant(
          of: find.byType(AllocationCreatePage),
          matching: find.text(l10n.navAllocation),
        ),
        findsOneWidget,
      );
      await _choose(tester, l10n.directoryService, 'Sample speech therapy');
      await tester.tap(find.text('Sample Speech Therapist'));
      await settle(tester);
      await tester.tap(
        find.widgetWithText(FilledButton, l10n.allocationCreate),
      );
      await settle(tester);
      expect(backend.requestsTo('POST', _assignments), hasLength(1));
      expect(location(router), AdminAllocationPaths.list);
      expect(find.byType(AllocationCreatePage), findsNothing);
    });

    testWidgets('refusals are explained, not treated as a session change', (
      tester,
    ) async {
      backend
        ..on(
          'GET',
          '$v1/admin/patients/$sampleChildOneId',
          FakeResponse.json(
            200,
            adminPatientBody(id: sampleChildOneId, status: 'active'),
          ),
        )
        ..on(
          'POST',
          _assignments,
          FakeResponse.problem(409, 'clinical_access_not_approved'),
        )
        ..on(
          'POST',
          _assignments,
          FakeResponse.problem(409, 'employee_inactive'),
        );
      final router = await open(
        tester,
        '${AdminAllocationPaths.create}?patientId=$sampleChildOneId',
      );
      await _choose(tester, l10n.directoryService, 'Sample speech therapy');
      await tester.tap(find.text('Sample Speech Therapist'));
      await settle(tester);
      final meCalls = backend.requestsTo('GET', '$v1/me').length;

      await tester.tap(
        find.widgetWithText(FilledButton, l10n.allocationCreate),
      );
      await settle(tester);
      expect(find.text(l10n.problemClinicalAccessNotApproved), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);

      await tester.tap(
        find.widgetWithText(FilledButton, l10n.allocationCreate),
      );
      await settle(tester);
      expect(find.text(l10n.problemEmployeeInactive), findsOneWidget);
      // Still on the form, still signed in: the session was not checked again.
      expect(location(router), startsWith(AdminAllocationPaths.create));
      expect(backend.requestsTo('GET', '$v1/me'), hasLength(meCalls));
    });
  });
}
