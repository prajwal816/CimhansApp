import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/clinic/common.dart';
import 'package:cimhans_care/features/clinic/therapist_clinic.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/clinic_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/test_app.dart';

// The therapist's patients, the clinical director's clinical access approval and the
// professional profile (THR-02, THR-03, THR-12, M04-C) against the fake API.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

const String _patients = '$v1/therapist/patients';
const String _access = '$v1/therapist/clinical-access';
const String _profile = '$v1/therapist/profile';

Finder _inDialog(Finder matching) =>
    find.descendant(of: find.byType(AlertDialog), matching: matching);

void main() {
  late FakeApi backend;

  setUp(() {
    backend = FakeApi()
      ..on('GET', announcementsPath, FakeResponse.json(200, announcementPage()))
      ..on('GET', clinicPath, FakeResponse.json(200, clinicBody()));
  });

  Future<GoRouter> open(
    WidgetTester tester,
    String location, {
    Session session = therapistSession,
  }) async {
    setWindowSize(tester, const Size(800, 3000));
    final router = await pumpRouterApp(
      tester,
      session: session,
      location: location,
      api: backend,
    );
    await settle(tester);
    return router;
  }

  group('my patients', () {
    testWidgets(
      'patients with an active assignment, each opening its overview',
      (tester) async {
        backend
          ..on('GET', _patients, FakeResponse.json(200, therapistPatientPage()))
          ..on(
            'GET',
            '$_patients/$sampleChildOneId',
            FakeResponse.json(200, therapistOverviewBody()),
          );
        await open(tester, TherapistClinicPaths.patients);
        expect(find.text(l10n.myPatientsNoAccessTitle), findsNothing);
        expect(find.text('Sample Child One'), findsOneWidget);
        expect(find.text('CIM-SAMPLE-0001 · 12 Apr 2019'), findsOneWidget);
        expect(
          find.text(l10n.myPatientsSince(date: '1 Dec 2026')),
          findsOneWidget,
        );

        await tester.tap(find.text('Sample Child One'));
        await settle(tester);
        expect(find.text(l10n.patientOverviewTitle), findsOneWidget);
      },
    );

    testWidgets('without approved clinical access: why the list is empty', (
      tester,
    ) async {
      backend.on(
        'GET',
        _patients,
        FakeResponse.json(200, therapistPatientPage(clinicalAccess: 'pending')),
      );
      await open(tester, TherapistClinicPaths.patients);
      expect(find.text(l10n.myPatientsNoAccessTitle), findsOneWidget);
      expect(find.text(l10n.myPatientsEmpty), findsOneWidget);
    });

    testWidgets(
      'the overview: contact only for guardians the team may contact',
      (tester) async {
        backend.on(
          'GET',
          '$_patients/$sampleChildOneId',
          FakeResponse.json(200, therapistOverviewBody()),
        );
        await open(tester, TherapistClinicPaths.patient(sampleChildOneId));
        expect(
          find.text(l10n.patientOverviewYou(name: 'Sample Speech Therapist')),
          findsOneWidget,
        );
        expect(find.text('Sample Occupational Therapist'), findsOneWidget);
        expect(find.text('sample.parent@example.com'), findsOneWidget);
        expect(find.text('+15555550123'), findsOneWidget);
        expect(find.text(l10n.patientOverviewNoContact), findsOneWidget);
        // Clinical sections arrive with later milestones, and say so; nothing is made up.
        expect(find.text(l10n.patientOverviewLater), findsOneWidget);
        expect(find.text(l10n.patientOverviewNotYet), findsNWidgets(7));
      },
    );

    testWidgets('a patient who is not theirs is not found', (tester) async {
      backend.on(
        'GET',
        '$_patients/$sampleChildTwoId',
        FakeResponse.problem(404, 'not_found'),
      );
      await open(tester, TherapistClinicPaths.patient(sampleChildTwoId));
      expect(find.byType(NotFoundState), findsOneWidget);
      expect(find.textContaining('Sample Child'), findsNothing);
    });
  });

  group('clinical access', () {
    testWidgets('only the clinical director has the page', (tester) async {
      backend.on('GET', _access, FakeResponse.json(200, clinicalAccessPage()));
      final router = await open(tester, TherapistClinicPaths.clinicalAccess);
      // A therapist without clinical_access.approve is sent back to "More".
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        '/therapist/more',
      );
      expect(find.text(l10n.navClinicalAccess), findsNothing);
      expect(backend.requestsTo('GET', _access), isEmpty);
    });

    testWidgets(
      'approve and revoke; never one\'s own; roles only once approved',
      (tester) async {
        backend
          ..on('GET', _access, FakeResponse.json(200, clinicalAccessPage()))
          ..on(
            'POST',
            '$_access/$occupationalTherapistProfileId/approve',
            FakeResponse.json(
              200,
              clinicalAccessEntry(
                profileId: occupationalTherapistProfileId,
                name: 'Sample Occupational Therapist',
              ),
            ),
          );
        await open(
          tester,
          TherapistClinicPaths.clinicalAccess,
          session: directorSession,
        );

        expect(find.text(l10n.clinicalAccessSelf), findsOneWidget);
        // One revoke (the approved therapist) and one approve (the pending one); none for self.
        expect(
          find.widgetWithText(OutlinedButton, l10n.clinicalAccessRevoke),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(FilledButton, l10n.clinicalAccessApprove),
          findsOneWidget,
        );
        // Clinical roles for the approved therapist only.
        final supervisor = roleLabel(l10n, 'clinical_supervisor');
        expect(
          find.text(l10n.clinicalRoleGrantAction(role: supervisor)),
          findsOneWidget,
        );
        expect(
          find.text(
            l10n.clinicalRolesHeld(roles: roleLabel(l10n, 'clinical_director')),
          ),
          findsOneWidget,
        );

        await tester.tap(
          find.widgetWithText(FilledButton, l10n.clinicalAccessApprove),
        );
        await settle(tester);
        expect(find.text(l10n.clinicalAccessApproveTitle), findsOneWidget);
        await tester.tap(_inDialog(find.text(l10n.clinicalAccessApprove)));
        await settle(tester);
        expect(
          backend.requestsTo(
            'POST',
            '$_access/$occupationalTherapistProfileId/approve',
          ),
          hasLength(1),
        );
        // The list is loaded again after the change.
        expect(backend.requestsTo('GET', _access), hasLength(2));
      },
    );

    testWidgets('revoking says how many assignments stay', (tester) async {
      backend.on('GET', _access, FakeResponse.json(200, clinicalAccessPage()));
      await open(
        tester,
        TherapistClinicPaths.clinicalAccess,
        session: directorSession,
      );
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.clinicalAccessRevoke),
      );
      await settle(tester);
      expect(
        find.text(
          l10n.clinicalAccessRevokeMessage(
            name: 'Sample Speech Therapist',
            count: 2,
          ),
        ),
        findsOneWidget,
      );
      await tester.tap(_inDialog(find.text(l10n.actionCancel)));
      await settle(tester);
      expect(backend.requests.where((r) => r.method == 'POST'), isEmpty);
    });

    testWidgets('a decision needs a recent sign-in', (tester) async {
      backend
        ..on('GET', _access, FakeResponse.json(200, clinicalAccessPage()))
        ..on(
          'POST',
          '$_access/$occupationalTherapistProfileId/approve',
          FakeResponse.problem(401, 'reauthentication_required'),
        );
      await open(
        tester,
        TherapistClinicPaths.clinicalAccess,
        session: directorSession,
      );
      await tester.tap(
        find.widgetWithText(FilledButton, l10n.clinicalAccessApprove),
      );
      await settle(tester);
      await tester.tap(_inDialog(find.text(l10n.clinicalAccessApprove)));
      await settle(tester);
      expect(find.text(l10n.stepUpTitle), findsOneWidget);
      await tester.tap(_inDialog(find.text(l10n.actionCancel)));
      await settle(tester);
      expect(find.text(l10n.stepUpTitle), findsNothing);
    });

    testWidgets('a clinical role goes to the account, through the M02 grant', (
      tester,
    ) async {
      const grant = '$v1/therapist/staff/$speechUserId/clinical-roles';
      backend
        ..on('GET', _access, FakeResponse.json(200, clinicalAccessPage()))
        ..on(
          'POST',
          grant,
          const FakeResponse.json(201, <String, Object?>{
            'userId': speechUserId,
            'roles': <String>['clinical_supervisor', 'therapist'],
          }),
        );
      await open(
        tester,
        TherapistClinicPaths.clinicalAccess,
        session: directorSession,
      );
      final supervisor = roleLabel(l10n, 'clinical_supervisor');
      await tester.tap(
        find.text(l10n.clinicalRoleGrantAction(role: supervisor)),
      );
      await settle(tester);
      await tester.tap(_inDialog(find.text(l10n.clinicalRoleGrant)));
      await settle(tester);
      expect(backend.requestsTo('POST', grant).single.body, <String, Object?>{
        'roleKey': 'clinical_supervisor',
      });
    });
  });

  group('professional profile', () {
    testWidgets(
      'a proposed change goes to the clinic; clearing a field sends null',
      (tester) async {
        backend
          ..on('GET', _profile, FakeResponse.json(200, ownProfileBody()))
          ..on('PATCH', _profile, FakeResponse.json(200, ownProfileBody()));
        await open(tester, TherapistClinicPaths.professionalProfile);
        expect(find.text(l10n.profilePublished), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextField, l10n.profileBio),
          '',
        );
        await tester.enterText(
          find.widgetWithText(TextField, l10n.profileExperienceYears),
          '7',
        );
        await tester.tap(find.text(l10n.profileSubmit));
        await settle(tester);

        final sent = backend.requestsTo('PATCH', _profile).single.body! as Map;
        expect(sent.containsKey('bio'), isTrue);
        expect(sent['bio'], isNull);
        expect(sent['experienceYears'], 7);
        expect(sent['languages'], <String>['en', 'te']);
        expect(sent['specializations'], <String>['Sample speech delay']);
      },
    );

    testWidgets('an invalid form is not sent', (tester) async {
      backend.on('GET', _profile, FakeResponse.json(200, ownProfileBody()));
      await open(tester, TherapistClinicPaths.professionalProfile);
      await tester.enterText(
        find.widgetWithText(TextField, l10n.profileExperienceYears),
        'many',
      );
      await tester.tap(find.text(l10n.profileSubmit));
      await settle(tester);
      expect(find.text(l10n.profileFormInvalid), findsOneWidget);
      expect(backend.requestsTo('PATCH', _profile), isEmpty);
    });

    testWidgets(
      'a waiting change can be withdrawn; no second proposal meanwhile',
      (tester) async {
        backend
          ..on(
            'GET',
            _profile,
            FakeResponse.json(
              200,
              ownProfileBody(
                pendingChange: <String, Object?>{
                  'id': profileChangeId,
                  'submittedAt': '2026-12-22T05:00:00.000Z',
                  'proposed': profileValues(experienceYears: 7),
                },
              ),
            ),
          )
          ..on(
            'DELETE',
            '$_profile/pending-change',
            const FakeResponse.noContent(),
          );
        await open(tester, TherapistClinicPaths.professionalProfile);
        expect(
          find.text(l10n.profilePending(date: '22 Dec 2026')),
          findsOneWidget,
        );
        expect(find.text(l10n.profileSubmit), findsNothing);
        await tester.tap(
          find.widgetWithText(OutlinedButton, l10n.profileWithdraw),
        );
        await settle(tester);
        await tester.tap(_inDialog(find.text(l10n.profileWithdraw)));
        await settle(tester);
        expect(
          backend.requestsTo('DELETE', '$_profile/pending-change'),
          hasLength(1),
        );
      },
    );

    testWidgets('the clinic\'s last decision, with its note', (tester) async {
      backend.on(
        'GET',
        _profile,
        FakeResponse.json(
          200,
          ownProfileBody(
            published: false,
            lastDecision: <String, Object?>{
              'status': 'rejected',
              'reviewedAt': '2026-12-22T05:00:00.000Z',
              'reviewNote': 'Synthetic: please shorten the biography.',
            },
          ),
        ),
      );
      await open(tester, TherapistClinicPaths.professionalProfile);
      expect(find.text(l10n.profileNotPublished), findsOneWidget);
      expect(
        find.text(
          l10n.profileLastRejected(
            note: 'Synthetic: please shorten the biography.',
          ),
        ),
        findsOneWidget,
      );
    });
  });
}
