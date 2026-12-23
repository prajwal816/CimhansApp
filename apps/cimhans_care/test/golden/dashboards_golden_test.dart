@Tags(<String>['golden'])
library;

import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fake_api.dart';
import '../helpers/test_app.dart';

/// States of the M03 screens that the shell images (`shells_golden_test.dart`, which show each
/// first screen with synthetic data) do not show. Synthetic data only. Regenerate with
/// `flutter test --update-goldens test/golden` after an intended visual change and review every
/// changed image.
void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  Future<void> capture(
    WidgetTester tester,
    String name, {
    required Session session,
    required String location,
    FakeApi? api,
    Size size = const Size(360, 1600),
    Brightness brightness = Brightness.light,
    double textScale = 1,
    Future<void> Function()? then,
  }) async {
    setWindowSize(tester, size);
    await pumpRouterApp(
      tester,
      session: session,
      location: location,
      api: api,
      brightness: brightness,
      textScale: textScale,
    );
    await then?.call();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/dashboards/$name.png'),
    );
  }

  const parent = SignedIn(
    accountType: AccountType.parent,
    fullName: 'Sample Parent',
  );

  testWidgets('support_w360_light', (tester) async {
    await capture(
      tester,
      'support_w360_light',
      session: parent,
      location: AppPaths.parentSupport,
    );
  });

  testWidgets('support_w1280_dark_x2', (tester) async {
    await capture(
      tester,
      'support_w1280_dark_x2',
      session: parent,
      location: AppPaths.parentSupport,
      size: const Size(1280, 1800),
      brightness: Brightness.dark,
      textScale: 2,
    );
  });

  testWidgets('parent_no_verified_child_w360', (tester) async {
    await capture(
      tester,
      'parent_no_verified_child_w360',
      session: parent,
      location: AppPaths.parentHome,
      size: const Size(360, 800),
      api: sampleBackend()
        ..only(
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
        ),
    );
  });

  testWidgets('parent_home_w1280_dark', (tester) async {
    await capture(
      tester,
      'parent_home_w1280_dark',
      session: parent,
      location: AppPaths.parentHome,
      size: const Size(1280, 1100),
      brightness: Brightness.dark,
    );
  });

  testWidgets('therapist_access_pending_w360', (tester) async {
    await capture(
      tester,
      'therapist_access_pending_w360',
      session: const SignedIn(
        accountType: AccountType.therapist,
        fullName: 'Sample Trainee Therapist',
      ),
      location: AppPaths.therapistHome,
      size: const Size(360, 800),
      api: sampleBackend()
        ..only(
          'GET',
          therapistDashboardPath,
          FakeResponse.json(
            200,
            therapistDashboardBody(clinicalAccess: 'pending'),
          ),
        ),
    );
  });

  for (final brightness in Brightness.values) {
    final name = 'admin_week_w360_${brightness.name}';
    testWidgets(name, (tester) async {
      await capture(
        tester,
        name,
        session: const SignedIn(
          accountType: AccountType.admin,
          permissions: Permissions.adminSections,
        ),
        location: AppPaths.adminHome,
        size: const Size(360, 2400),
        brightness: brightness,
      );
    });
  }

  testWidgets('admin_week_table_w360', (tester) async {
    await capture(
      tester,
      'admin_week_table_w360',
      session: const SignedIn(
        accountType: AccountType.admin,
        permissions: Permissions.adminSections,
      ),
      location: AppPaths.adminHome,
      size: const Size(360, 2400),
      then: () async {
        await tester.tap(find.widgetWithText(TextButton, l10n.chartShowTable));
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('sign_in_after_idle_lock_w360', (tester) async {
    await capture(
      tester,
      'sign_in_after_idle_lock_w360',
      session: const SignedOut(ended: true, idleMinutes: 30),
      location: AppPaths.signIn,
      size: const Size(360, 800),
    );
  });
}
