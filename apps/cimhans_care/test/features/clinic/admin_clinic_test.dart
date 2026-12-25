import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/clinic/admin_audit.dart';
import 'package:cimhans_care/features/clinic/admin_clinic.dart';
import 'package:cimhans_care/features/clinic/admin_guardians.dart';
import 'package:cimhans_care/features/clinic/common.dart';
import 'package:cimhans_care/features/clinic/download/text_download.dart';
import 'package:cimhans_care/features/clinic/therapist_clinic.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/clinic_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/test_app.dart';

// The service catalogue, clinic settings, roles, the audit log, the work queues and who
// reaches which page (ADM-04, ADM-06, ADM-07; M04-D and M04-E), against the fake API. No real
// fee, duration, opening hour or holiday: CIMHANS has confirmed none of them (D5, D12).

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

const String _services = '$v1/admin/services';
const String _service = '$_services/$speechServiceId';
const String _settings = '$v1/admin/clinic-settings';
const String _branch = '$v1/admin/branches/$branchId';
const String _holidays = '$v1/admin/holidays';
const String _roles = '$v1/admin/roles';
const String _audit = '$v1/admin/audit-logs';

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
      ..on('GET', announcementsPath, FakeResponse.json(200, announcementPage()))
      ..on(
        'GET',
        adminDashboardPath,
        FakeResponse.json(200, adminDashboardBody()),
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

  group('services', () {
    testWidgets('the catalogue marks what is not configured or not bookable', (
      tester,
    ) async {
      backend.on('GET', _services, FakeResponse.json(200, adminServiceList()));
      await open(tester, AdminClinicPaths.services);
      expect(find.text(l10n.servicesD5Notice), findsOneWidget);
      expect(
        find.text(
          '${l10n.serviceMinutes(minutes: 45)} · ${feeLabel(l10n, 123456)}',
        ),
        findsOneWidget,
      );
      // Nothing is invented for a service CIMHANS has not configured, and an empty fee never
      // reads as a confirmed one (D5): in plain words, not only the text's key.
      expect(
        find.text('${l10n.serviceNoDuration} · ${l10n.feeNotPublished}'),
        findsOneWidget,
      );
      expect(find.text('No duration set · Fee not published'), findsOneWidget);
      // Counts read as words, in the singular where it is one.
      expect(
        find.text('Offered by 2 employees; 1 active assignment'),
        findsOneWidget,
      );
      expect(
        find.text('Offered by no employee; no active assignments'),
        findsOneWidget,
      );
      expect(find.text(l10n.serviceInactive), findsOneWidget);
      expect(find.text(l10n.serviceNotBookable), findsNWidgets(2));
      expect(find.text(l10n.serviceBookable), findsNothing);
    });

    testWidgets('a new service: the code and the fee are checked', (
      tester,
    ) async {
      backend
        ..on(
          'POST',
          _services,
          FakeResponse.json(
            201,
            adminServiceBody(
              id: unconfiguredServiceId,
              code: 'sample_group',
              name: 'Sample group therapy',
              configured: false,
            ),
          ),
        )
        ..on(
          'GET',
          '$_services/$unconfiguredServiceId',
          FakeResponse.json(
            200,
            adminServiceBody(
              id: unconfiguredServiceId,
              code: 'sample_group',
              name: 'Sample group therapy',
              configured: false,
            ),
          ),
        );
      final router = await open(tester, AdminClinicPaths.newService);
      await tester.enterText(
        find.widgetWithText(TextField, l10n.serviceCode),
        'Sample Code',
      );
      await tester.enterText(
        find.widgetWithText(TextField, l10n.serviceName),
        'S',
      );
      await tester.enterText(
        find.widgetWithText(TextField, l10n.serviceFee),
        '12.345',
      );
      await tester.tap(find.widgetWithText(FilledButton, l10n.actionSave));
      await settle(tester);
      expect(
        find.text(
          <String>[
            l10n.serviceCodeError,
            l10n.serviceNameError,
            l10n.serviceFeeError,
          ].join(' '),
        ),
        findsOneWidget,
      );
      expect(backend.requestsTo('POST', _services), isEmpty);

      await tester.enterText(
        find.widgetWithText(TextField, l10n.serviceCode),
        'sample_group',
      );
      await tester.enterText(
        find.widgetWithText(TextField, l10n.serviceName),
        'Sample group therapy',
      );
      await tester.enterText(
        find.widgetWithText(TextField, l10n.serviceFee),
        '1500.5',
      );
      await tester.tap(find.widgetWithText(FilledButton, l10n.actionSave));
      await settle(tester);
      // Inactive and not bookable until the clinic decides otherwise; the fee in paise.
      expect(
        backend.requestsTo('POST', _services).single.body,
        <String, Object?>{
          'code': 'sample_group',
          'division': 'child_development_centre',
          'name': 'Sample group therapy',
          'isClinical': true,
          'consultationModes': <String>['in_person'],
          'feePaise': 150050,
          'isActive': false,
          'sortOrder': 0,
          'bookableByParent': false,
          'bookableForProspective': false,
        },
      );
      expect(location(router), AdminClinicPaths.service(unconfiguredServiceId));
    });

    testWidgets('a code that exists already is explained', (tester) async {
      backend.on(
        'POST',
        _services,
        FakeResponse.problem(409, 'already_exists'),
      );
      await open(tester, AdminClinicPaths.newService);
      await tester.enterText(
        find.widgetWithText(TextField, l10n.serviceCode),
        'speech_therapy',
      );
      await tester.enterText(
        find.widgetWithText(TextField, l10n.serviceName),
        'Sample speech therapy',
      );
      await tester.tap(find.widgetWithText(FilledButton, l10n.actionSave));
      await settle(tester);
      expect(find.text(l10n.serviceExists), findsOneWidget);
    });

    testWidgets('changes send the version read; an emptied fee is cleared', (
      tester,
    ) async {
      backend
        ..on('GET', _service, FakeResponse.json(200, adminServiceBody()))
        ..on(
          'GET',
          _service,
          FakeResponse.json(200, adminServiceBody(version: 5)),
        )
        ..on(
          'PATCH',
          _service,
          FakeResponse.json(200, adminServiceBody(version: 5)),
        );
      await open(tester, AdminClinicPaths.service(speechServiceId));
      // The code and the clinical kind stay as they are.
      expect(find.widgetWithText(TextField, l10n.serviceCode), findsNothing);
      expect(find.text('speech_therapy'), findsOneWidget);
      expect(find.text(l10n.serviceNotReady), findsOneWidget);
      expect(find.widgetWithText(TextField, '1234.56'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, l10n.serviceFee),
        '',
      );
      await tester.tap(find.widgetWithText(FilledButton, l10n.actionSave));
      await settle(tester);
      final first = backend.requestsTo('PATCH', _service).single;
      expect(first.ifMatch, '"4"');
      final sent = first.body! as Map;
      expect(sent.containsKey('feePaise'), isTrue);
      expect(sent['feePaise'], isNull);
      expect(sent['defaultDurationMinutes'], 45);
      expect(sent.containsKey('code'), isFalse);
      expect(sent.containsKey('isClinical'), isFalse);

      // The form shows the saved service and can be saved again with its new version.
      await tester.tap(find.widgetWithText(FilledButton, l10n.actionSave));
      await settle(tester);
      expect(backend.requestsTo('PATCH', _service), hasLength(2));
      expect(backend.requestsTo('PATCH', _service).last.ifMatch, '"5"');
    });
  });

  group('clinic settings', () {
    setUp(() {
      backend
        ..on('GET', _settings, FakeResponse.json(200, clinicSettingsBody()))
        ..on('GET', _holidays, FakeResponse.json(200, holidayList()));
    });

    testWidgets(
      'unconfirmed details are flagged and cannot be confirmed here',
      (tester) async {
        await open(tester, AdminClinicPaths.clinic);
        expect(find.text(l10n.clinicNotConfirmedTitle), findsOneWidget);
        expect(find.text(l10n.clinicNotConfirmed), findsOneWidget);
        expect(find.byType(Switch), findsNothing);
        expect(
          find.text(
            l10n.clinicHoursEntry(
              day: ClinicTime.weekdayName(1, 'en'),
              opens: ClinicTime.clockTime('09:00', 'en'),
              closes: ClinicTime.clockTime('18:00', 'en'),
            ),
          ),
          findsOneWidget,
        );
        expect(find.text('Sample holiday'), findsOneWidget);
      },
    );

    testWidgets('confirmed details carry no warning', (tester) async {
      backend.only(
        'GET',
        _settings,
        FakeResponse.json(200, clinicSettingsBody(confirmed: true)),
      );
      await open(tester, AdminClinicPaths.clinic);
      expect(find.text(l10n.clinicNotConfirmedTitle), findsNothing);
    });

    testWidgets('the website must use https', (tester) async {
      backend.on(
        'PATCH',
        _settings,
        FakeResponse.json(200, clinicSettingsBody()),
      );
      await open(tester, AdminClinicPaths.clinic);
      await tester.tap(find.widgetWithText(TextButton, l10n.adminPatientEdit));
      await settle(tester);
      await tester.enterText(
        _inDialog(find.widgetWithText(TextField, l10n.clinicWebsite)),
        'http://clinic.example.com/',
      );
      await _confirm(tester, l10n.actionSave);
      expect(_inDialog(find.text(l10n.clinicDetailsError)), findsOneWidget);
      expect(backend.requestsTo('PATCH', _settings), isEmpty);

      await tester.enterText(
        _inDialog(find.widgetWithText(TextField, l10n.clinicWebsite)),
        '',
      );
      await _confirm(tester, l10n.actionSave);
      final sent = backend.requestsTo('PATCH', _settings).single.body! as Map;
      expect(sent['name'], 'Sample Clinic');
      expect(sent.containsKey('website'), isTrue);
      expect(sent['website'], isNull);
      expect(backend.requestsTo('GET', _settings), hasLength(2));
    });

    testWidgets('opening hours: each open day needs a valid range', (
      tester,
    ) async {
      backend.on(
        'PUT',
        '$_branch/hours',
        FakeResponse.json(200, <String, Object?>{
          ...(clinicSettingsBody()['branches']! as List).single
              as Map<String, Object?>,
        }),
      );
      await open(tester, AdminClinicPaths.clinic);
      await tester.tap(
        find.widgetWithText(OutlinedButton, l10n.clinicEditHours),
      );
      await settle(tester);
      await tester.enterText(
        _inDialog(find.widgetWithText(TextField, l10n.clinicClosesAt)),
        '08:00',
      );
      await _confirm(tester, l10n.actionSave);
      expect(_inDialog(find.text(l10n.clinicHoursError)), findsOneWidget);
      await tester.enterText(
        _inDialog(find.widgetWithText(TextField, l10n.clinicClosesAt)),
        '17:30',
      );
      await _confirm(tester, l10n.actionSave);
      expect(
        backend.requestsTo('PUT', '$_branch/hours').single.body,
        <String, Object?>{
          'hours': <Object?>[
            <String, Object?>{
              'weekday': 1,
              'opensAt': '09:00',
              'closesAt': '17:30',
            },
          ],
        },
      );
    });

    testWidgets('holidays are added and removed', (tester) async {
      backend
        ..on('GET', _holidays, FakeResponse.json(200, holidayList()))
        ..on('GET', _holidays, FakeResponse.json(200, holidayList(empty: true)))
        ..on(
          'POST',
          _holidays,
          const FakeResponse.json(201, <String, Object?>{
            'id': holidayId,
            'date': '2026-12-24',
            'name': 'Sample closure day',
            'branchCode': null,
          }),
        )
        ..on('DELETE', '$_holidays/$holidayId', const FakeResponse.noContent());
      await open(tester, AdminClinicPaths.clinic);
      await tester.tap(find.widgetWithText(TextButton, l10n.clinicHolidayAdd));
      await settle(tester);
      await _confirm(tester, l10n.clinicHolidayAdd);
      expect(_inDialog(find.text(l10n.clinicHolidayError)), findsOneWidget);
      await tester.tap(_inDialog(find.text(l10n.clinicHolidayDate)));
      await settle(tester);
      await tester.tap(find.text('24'));
      await tester.tap(find.text('OK'));
      await settle(tester);
      await tester.enterText(
        _inDialog(find.widgetWithText(TextField, l10n.clinicHolidayName)),
        'Sample closure day',
      );
      await _confirm(tester, l10n.clinicHolidayAdd);
      // No branch chosen: the holiday applies to every branch.
      expect(
        backend.requestsTo('POST', _holidays).single.body,
        <String, Object?>{'date': '2026-12-24', 'name': 'Sample closure day'},
      );

      await tester.tap(
        find.widgetWithText(TextButton, l10n.clinicHolidayRemove),
      );
      await settle(tester);
      await _confirm(tester, l10n.clinicHolidayRemove);
      expect(
        backend.requestsTo('DELETE', '$_holidays/$holidayId'),
        hasLength(1),
      );
      expect(find.text(l10n.clinicNoHolidays), findsOneWidget);
    });
  });

  group('roles', () {
    setUp(() {
      backend.on('GET', _roles, FakeResponse.json(200, roleListBody()));
    });

    testWidgets(
      'with roles.view, roles and holders are shown, nothing changed',
      (tester) async {
        await open(tester, AdminClinicPaths.roles);
        expect(find.text('Front desk'), findsOneWidget);
        expect(find.text('Sample Clinical Director'), findsOneWidget);
        expect(find.text(l10n.rolesClinicalDirectorOnly), findsOneWidget);
        expect(find.text(l10n.clinicalRoleRevoke), findsNothing);
      },
    );

    testWidgets(
      'with roles.manage, admin roles are revoked, clinical ones not',
      (tester) async {
        backend.on(
          'DELETE',
          '$v1/admin/users/$speechUserId/roles/front_desk',
          const FakeResponse.json(200, <String, Object?>{
            'userId': speechUserId,
            'roles': <String>[],
          }),
        );
        await open(tester, AdminClinicPaths.roles, session: superAdminSession);
        // Only the clinical director grants and revokes clinical roles.
        expect(find.text(l10n.clinicalRoleRevoke), findsOneWidget);
        await tester.tap(find.text(l10n.clinicalRoleRevoke));
        await settle(tester);
        expect(
          find.text(
            l10n.clinicalRoleRevokeMessage(
              name: 'Sample Front Desk',
              role: 'Front desk',
            ),
          ),
          findsOneWidget,
        );
        await _confirm(tester, l10n.clinicalRoleRevoke);
        expect(
          backend.requestsTo(
            'DELETE',
            '$v1/admin/users/$speechUserId/roles/front_desk',
          ),
          hasLength(1),
        );
        expect(backend.requestsTo('GET', _roles), hasLength(2));
      },
    );
  });

  group('audit log', () {
    setUp(() {
      backend.on('GET', _audit, FakeResponse.json(200, auditPage()));
    });

    testWidgets(
      'nothing is searched until asked; invalid filters are refused',
      (tester) async {
        await open(
          tester,
          AdminAuditPaths.auditLog,
          session: superAdminSession,
        );
        expect(find.text(l10n.auditNotSearched), findsOneWidget);
        expect(backend.requestsTo('GET', _audit), isEmpty);
        // The two id filters need different ids: an account id and a patient's record id.
        expect(
          find.text(
            'Optional: the complete account id of the person who acted',
          ),
          findsOneWidget,
        );
        expect(
          find.text('Optional: the complete record id of the patient'),
          findsOneWidget,
        );

        await tester.enterText(
          find.widgetWithText(TextField, l10n.auditActor),
          'not-an-id',
        );
        await tester.tap(find.widgetWithText(FilledButton, l10n.auditSearch));
        await settle(tester);
        expect(find.text(l10n.auditFilterError), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextField, l10n.auditActor),
          '',
        );
        await tester.enterText(
          find.widgetWithText(TextField, l10n.auditAction),
          'Guardian link',
        );
        await tester.tap(find.widgetWithText(FilledButton, l10n.auditSearch));
        await settle(tester);
        expect(find.text(l10n.auditFilterError), findsOneWidget);
        expect(backend.requestsTo('GET', _audit), isEmpty);
      },
    );

    testWidgets('a search sends its filters and shows the entries', (
      tester,
    ) async {
      await open(tester, AdminAuditPaths.auditLog, session: superAdminSession);
      await tester.enterText(
        find.widgetWithText(TextField, l10n.auditAction),
        'guardian_link.verify',
      );
      await tester.enterText(
        find.widgetWithText(TextField, l10n.auditActor),
        parentUserId,
      );
      await _choose(tester, l10n.auditCategory, l10n.auditCategoryPatients);
      await _choose(tester, l10n.auditOutcome, l10n.auditOutcomeSuccess);
      await tester.tap(find.widgetWithText(FilledButton, l10n.auditSearch));
      await settle(tester);
      expect(backend.requestsTo('GET', _audit).single.query, <String, Object?>{
        'actorUserId': parentUserId,
        'action': 'guardian_link.verify',
        'category': 'patients',
        'outcome': 'success',
      });
      expect(find.text('guardian_link.verify'), findsWidgets);
      expect(
        find.text(
          l10n.auditActorValue(
            type: l10n.auditActorAdmin,
            name: 'Sample Front Desk',
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('method=in_person_documents'), findsOneWidget);
      expect(find.text('synthetic-request-id'), findsOneWidget);
    });

    testWidgets(
      'an entry of a later milestone without a category still shows',
      (tester) async {
        backend.only(
          'GET',
          _audit,
          FakeResponse.json(
            200,
            auditPage(
              items: <Map<String, Object?>>[
                auditEntry(action: 'appointment.create', category: null),
              ],
            ),
          ),
        );
        await open(
          tester,
          AdminAuditPaths.auditLog,
          session: superAdminSession,
        );
        await tester.tap(find.widgetWithText(FilledButton, l10n.auditSearch));
        await settle(tester);
        expect(find.text('appointment.create'), findsOneWidget);
        // Only the filter carries the category label; the entry has none.
        expect(find.text(l10n.auditCategory), findsOneWidget);
      },
    );

    testWidgets('the export is offered only where a file can be saved', (
      tester,
    ) async {
      await open(tester, AdminAuditPaths.auditLog, session: superAdminSession);
      // Tests run outside a browser, as the Android and iOS apps do.
      expect(canDownloadText, isFalse);
      expect(find.text(l10n.auditExport), findsNothing);
      expect(find.text(l10n.auditExportWebOnly), findsOneWidget);
    });

    testWidgets('without audit.view the page is not reachable', (tester) async {
      final router = await open(tester, AdminAuditPaths.auditLog);
      expect(location(router), '/admin/more');
      expect(backend.requestsTo('GET', _audit), isEmpty);
    });
  });

  group('queues', () {
    testWidgets('counts come from the dashboard; later work is not opened', (
      tester,
    ) async {
      backend.on(
        'GET',
        '$v1/admin/guardian-links',
        FakeResponse.json(200, guardianLinkPage()),
      );
      final router = await open(
        tester,
        AdminAuditPaths.queues,
        session: frontDeskSession,
      );
      expect(find.text(l10n.queueGuardianVerifications), findsOneWidget);
      expect(find.text(l10n.queueWaiting(count: 1)), findsNWidgets(3));
      expect(find.text(l10n.queueLaterAppointments), findsOneWidget);
      expect(find.text(l10n.queueLaterMessages), findsOneWidget);
      // The front desk does not review profile changes.
      expect(find.text(l10n.profileChangesTitle), findsNothing);

      await tester.tap(find.text(l10n.queueBookingRequests));
      await settle(tester);
      expect(location(router), AdminAuditPaths.queues);

      await tester.tap(find.text(l10n.queueGuardianVerifications));
      await settle(tester);
      expect(location(router), AdminGuardiansPaths.queue);
    });

    testWidgets('without counts the queues say so', (tester) async {
      backend.only(
        'GET',
        adminDashboardPath,
        FakeResponse.problem(503, 'unavailable'),
      );
      await open(tester, AdminAuditPaths.queues, session: frontDeskSession);
      expect(find.text(l10n.queueCountsUnavailable), findsOneWidget);
      expect(find.text(l10n.queueGuardianVerifications), findsOneWidget);
      expect(find.text(l10n.queueWaiting(count: 1)), findsNothing);
    });
  });

  group('who reaches which page', () {
    testWidgets('More lists the M04 sections a clinic admin holds', (
      tester,
    ) async {
      await open(tester, '/admin/more');
      for (final label in <String>[
        l10n.navGuardians,
        l10n.navParents,
        l10n.navEmployees,
        l10n.navAllocation,
        l10n.navServices,
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text(l10n.navAuditLog), findsNothing);
    });

    testWidgets('the front desk sees guardians only, and no clinic settings', (
      tester,
    ) async {
      final router = await open(
        tester,
        '/admin/more',
        session: frontDeskSession,
      );
      expect(find.text(l10n.navGuardians), findsOneWidget);
      for (final label in <String>[
        l10n.navParents,
        l10n.navEmployees,
        l10n.navAllocation,
        l10n.navServices,
        l10n.navAuditLog,
      ]) {
        expect(find.text(label), findsNothing, reason: label);
      }
      for (final path in <String>[
        '/admin/more/employees',
        '/admin/more/allocation/new',
        '/admin/more/services/new',
        '/admin/more/parents',
      ]) {
        router.go(path);
        await settle(tester);
        expect(location(router), '/admin/more', reason: path);
      }
      router.go(AdminClinicPaths.clinic);
      await settle(tester);
      expect(location(router), AdminClinicPaths.settings);
      expect(find.text(l10n.clinicSettingsTitle), findsNothing);
      expect(find.text(l10n.rolesTitle), findsNothing);
    });

    testWidgets('settings lead the clinic admin to clinic settings and roles', (
      tester,
    ) async {
      backend.on('GET', _roles, FakeResponse.json(200, roleListBody()));
      final router = await open(tester, AdminClinicPaths.settings);
      expect(find.text(l10n.clinicSettingsTitle), findsOneWidget);
      await tester.tap(find.text(l10n.rolesTitle));
      await settle(tester);
      expect(location(router), AdminClinicPaths.roles);
    });

    testWidgets('roles are not reachable without roles.view', (tester) async {
      final router = await open(
        tester,
        AdminClinicPaths.roles,
        session: billingSession,
      );
      expect(location(router), AdminClinicPaths.settings);
      expect(backend.requestsTo('GET', _roles), isEmpty);
    });

    testWidgets('clinical access is listed for the clinical director', (
      tester,
    ) async {
      await open(tester, '/therapist/more', session: directorSession);
      expect(find.text(l10n.navClinicalAccess), findsOneWidget);
    });

    testWidgets('clinical access is not listed for other therapists', (
      tester,
    ) async {
      await open(tester, '/therapist/more', session: therapistSession);
      expect(find.text(l10n.navClinicalAccess), findsNothing);
    });

    testWidgets('the professional profile needs profile.manage_own', (
      tester,
    ) async {
      const withoutProfile = SignedIn(
        accountType: AccountType.therapist,
        permissions: <String>{'patients.view_assigned'},
        fullName: 'Sample Speech Therapist',
        idleLockMinutes: 30,
      );
      final router = await open(
        tester,
        TherapistClinicPaths.professionalProfile,
        session: withoutProfile,
      );
      expect(location(router), AppPaths.settingsOf(AccountType.therapist));
      expect(find.text(l10n.profileTitle), findsNothing);
    });
  });
}
