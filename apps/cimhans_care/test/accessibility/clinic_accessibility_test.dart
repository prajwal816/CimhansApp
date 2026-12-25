import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/clinic/admin_audit.dart';
import 'package:cimhans_care/features/clinic/admin_clinic.dart';
import 'package:cimhans_care/features/clinic/admin_employees.dart';
import 'package:cimhans_care/features/clinic/admin_guardians.dart';
import 'package:cimhans_care/features/clinic/admin_patients.dart';
import 'package:cimhans_care/features/clinic/parent_children.dart';
import 'package:cimhans_care/features/clinic/therapist_clinic.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/clinic_fixtures.dart';
import '../helpers/fake_api.dart';
import '../helpers/heading_order.dart';
import '../helpers/test_app.dart';

/// The guidelines of `docs/06-ui-spec.md` §8 (touch targets, labels, text contrast, headings
/// read before the text of their section) on the M04 pages, with their content, in both
/// themes, on a phone and a desktop width. The windows are tall enough for every section: the
/// guidelines skip what is not on screen.
Future<void> _expectGuidelines(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  await expectLater(tester, meetsGuideline(headingOrderGuideline));
}

final AppLocalizations _l10n = lookupAppLocalizations(const Locale('en'));

typedef _Page = ({
  String name,
  SignedIn session,
  String location,
  void Function(FakeApi api) answers,
  Future<void> Function(WidgetTester tester)? then,
});

final List<_Page> _pages = <_Page>[
  (
    name: 'children list',
    session: parentSession,
    location: ParentChildrenPaths.list,
    answers: (api) => api.on(
      'GET',
      '$v1/parent/children',
      FakeResponse.json(200, childListBody()),
    ),
    then: null,
  ),
  (
    name: 'child registration',
    session: parentSession,
    location: ParentChildrenPaths.register,
    answers: (api) {},
    // The form with its errors.
    then: (tester) async {
      await tester.tap(find.text(_l10n.registerChildReview));
      await settle(tester);
    },
  ),
  (
    name: 'child profile',
    session: parentSession,
    location: ParentChildrenPaths.child(sampleChildOneId),
    answers: (api) => api
      ..on(
        'GET',
        '$v1/parent/children/$sampleChildOneId',
        FakeResponse.json(200, childProfileBody()),
      )
      ..on(
        'GET',
        '$v1/parent/children/$sampleChildOneId/care-team',
        FakeResponse.json(200, careTeamBody()),
      ),
    then: null,
  ),
  (
    name: 'therapist patients',
    session: therapistSession,
    location: TherapistClinicPaths.patients,
    answers: (api) => api.on(
      'GET',
      '$v1/therapist/patients',
      FakeResponse.json(200, therapistPatientPage()),
    ),
    then: null,
  ),
  (
    name: 'patient overview',
    session: therapistSession,
    location: TherapistClinicPaths.patient(sampleChildOneId),
    answers: (api) => api.on(
      'GET',
      '$v1/therapist/patients/$sampleChildOneId',
      FakeResponse.json(200, therapistOverviewBody()),
    ),
    then: null,
  ),
  (
    name: 'clinical access',
    session: directorSession,
    location: TherapistClinicPaths.clinicalAccess,
    answers: (api) => api.on(
      'GET',
      '$v1/therapist/clinical-access',
      FakeResponse.json(200, clinicalAccessPage()),
    ),
    then: null,
  ),
  (
    name: 'admin patient',
    session: frontDeskSession,
    location: AdminPatientsPaths.patient(sampleChildThreeId),
    answers: (api) => api.on(
      'GET',
      '$v1/admin/patients/$sampleChildThreeId',
      FakeResponse.json(
        200,
        adminPatientBody(status: 'active', withAssignment: true),
      ),
    ),
    then: null,
  ),
  (
    name: 'guardian link',
    session: frontDeskSession,
    location: AdminGuardiansPaths.link(pendingLinkId),
    answers: (api) => api.on(
      'GET',
      '$v1/admin/guardian-links/$pendingLinkId',
      FakeResponse.json(200, guardianLinkDetail()),
    ),
    then: null,
  ),
  (
    name: 'employee',
    session: clinicAdminSession,
    location: AdminEmployeesPaths.employee(speechEmployeeId),
    answers: (api) => api.on(
      'GET',
      '$v1/admin/employees/$speechEmployeeId',
      FakeResponse.json(200, employeeBody()),
    ),
    then: null,
  ),
  (
    name: 'service form',
    session: clinicAdminSession,
    location: AdminClinicPaths.service(speechServiceId),
    answers: (api) => api.on(
      'GET',
      '$v1/admin/services/$speechServiceId',
      FakeResponse.json(200, adminServiceBody()),
    ),
    then: null,
  ),
  (
    name: 'clinic settings',
    session: clinicAdminSession,
    location: AdminClinicPaths.clinic,
    answers: (api) => api
      ..on(
        'GET',
        '$v1/admin/clinic-settings',
        FakeResponse.json(200, clinicSettingsBody()),
      )
      ..on('GET', '$v1/admin/holidays', FakeResponse.json(200, holidayList())),
    then: null,
  ),
  (
    name: 'audit log',
    session: superAdminSession,
    location: AdminAuditPaths.auditLog,
    answers: (api) => api.on(
      'GET',
      '$v1/admin/audit-logs',
      FakeResponse.json(200, auditPage()),
    ),
    // With the results of a search.
    then: (tester) async {
      await tester.tap(find.widgetWithText(FilledButton, _l10n.auditSearch));
      await settle(tester);
    },
  ),
];

void main() {
  for (final page in _pages) {
    for (final (width, height) in <(double, double)>[
      (360, 6000),
      (1280, 4000),
    ]) {
      for (final brightness in Brightness.values) {
        testWidgets('${page.name}, $width dp, ${brightness.name}', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          final api = FakeApi()
            ..on(
              'GET',
              announcementsPath,
              FakeResponse.json(200, announcementPage()),
            );
          page.answers(api);
          setWindowSize(tester, Size(width, height));
          await pumpRouterApp(
            tester,
            session: page.session,
            location: page.location,
            api: api,
            brightness: brightness,
          );
          await settle(tester);
          await page.then?.call(tester);
          await _expectGuidelines(tester);
          handle.dispose();
        });
      }
    }

    // Twice the text size on a phone: nothing may overflow or overlap (layout errors fail the
    // test), and the guidelines still hold.
    testWidgets('${page.name}, 360 dp, text × 2', (tester) async {
      final handle = tester.ensureSemantics();
      final api = FakeApi()
        ..on(
          'GET',
          announcementsPath,
          FakeResponse.json(200, announcementPage()),
        );
      page.answers(api);
      setWindowSize(tester, const Size(360, 12000));
      await pumpRouterApp(
        tester,
        session: page.session,
        location: page.location,
        api: api,
        textScale: 2,
      );
      await settle(tester);
      await page.then?.call(tester);
      await _expectGuidelines(tester);
      handle.dispose();
    });
  }
}
