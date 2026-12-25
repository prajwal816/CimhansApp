import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/dev/component_catalog.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/auth_screens.dart';
import '../helpers/heading_order.dart';
import '../helpers/test_app.dart';

/// Flutter's accessibility guidelines (`docs/06-ui-spec.md` §8): touch targets of at least
/// 48 × 48 (Android) and 44 × 44 (iOS), a label on every tappable control, and text contrast of
/// at least 4.5:1 (3:1 for large text); and ours: headings read before the text of their
/// section.
Future<void> _expectGuidelines(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  await expectLater(tester, meetsGuideline(headingOrderGuideline));
}

Session _sessionFor(AccountType type) => SignedIn(
  accountType: type,
  permissions: type == AccountType.admin
      ? Permissions.adminSections
      : const <String>{},
);

void main() {
  testWidgets('the contrast check can fail in this test setup', (tester) async {
    // Guards the guideline against becoming a no-op, for example if real fonts were loaded
    // here: anti-aliased glyphs make it sample blended colours (see
    // test/golden/flutter_test_config.dart).
    final handle = tester.ensureSemantics();
    await pumpThemed(
      tester,
      const Scaffold(
        body: Center(
          child: Text(
            'Sample low-contrast text',
            style: TextStyle(color: Color(0xFFD4D4D4)),
          ),
        ),
      ),
    );
    final evaluation = await textContrastGuideline.evaluate(tester);
    expect(evaluation.passed, isFalse);
    handle.dispose();
  });

  for (final spec in RoleShellSpec.all) {
    for (final width in <double>[360, 768, 1024, 1440]) {
      for (final brightness in Brightness.values) {
        testWidgets(
          '${spec.accountType.name} shell, $width dp, ${brightness.name}',
          (tester) async {
            final handle = tester.ensureSemantics();
            setWindowSize(tester, Size(width, 900));
            await pumpRouterApp(
              tester,
              session: _sessionFor(spec.accountType),
              location: spec.homePath,
              brightness: brightness,
            );
            await _expectGuidelines(tester);
            handle.dispose();
          },
        );
      }
    }

    testWidgets('${spec.accountType.name} "More" page', (tester) async {
      final handle = tester.ensureSemantics();
      setWindowSize(tester, const Size(360, 900));
      await pumpRouterApp(
        tester,
        session: _sessionFor(spec.accountType),
        location: spec.morePath,
      );
      await _expectGuidelines(tester);
      handle.dispose();
    });
  }

  // The first screens (M03) and Support as a whole: the window is tall enough for every
  // section, since the guidelines skip what is not on screen. The admin chart also as a table.
  for (final (name, type, location) in <(String, AccountType, String)>[
    ('parent home', AccountType.parent, AppPaths.parentHome),
    ('therapist today', AccountType.therapist, AppPaths.therapistHome),
    ('admin overview', AccountType.admin, AppPaths.adminHome),
    ('support', AccountType.parent, AppPaths.parentSupport),
  ]) {
    for (final (width, height) in <(double, double)>[
      (360, 5000),
      (1280, 3000),
    ]) {
      for (final brightness in Brightness.values) {
        testWidgets('$name, whole page, $width dp, ${brightness.name}', (
          tester,
        ) async {
          final handle = tester.ensureSemantics();
          setWindowSize(tester, Size(width, height));
          await pumpRouterApp(
            tester,
            session: _sessionFor(type),
            location: location,
            brightness: brightness,
          );
          await _expectGuidelines(tester);
          final table = find.widgetWithText(
            TextButton,
            lookupAppLocalizations(const Locale('en')).chartShowTable,
          );
          if (table.evaluate().isNotEmpty) {
            await tester.tap(table);
            await tester.pumpAndSettle();
            await _expectGuidelines(tester);
          }
          handle.dispose();
        });
      }
    }
  }

  for (final brightness in Brightness.values) {
    testWidgets('welcome screen, ${brightness.name}', (tester) async {
      final handle = tester.ensureSemantics();
      setWindowSize(tester, const Size(360, 800));
      await pumpRouterApp(
        tester,
        session: const SignedOut(),
        location: AppPaths.welcome,
        brightness: brightness,
      );
      await _expectGuidelines(tester);
      handle.dispose();
    });

    testWidgets('not-found screen, ${brightness.name}', (tester) async {
      final handle = tester.ensureSemantics();
      setWindowSize(tester, const Size(360, 800));
      await pumpRouterApp(
        tester,
        session: const SignedOut(),
        location: '/no-such-page',
        brightness: brightness,
      );
      await _expectGuidelines(tester);
      handle.dispose();
    });

    for (final screen in authScreens) {
      testWidgets('${screen.name} screen, ${brightness.name}', (tester) async {
        final handle = tester.ensureSemantics();
        // Tall enough that the whole form is on screen: the guidelines skip what is not.
        setWindowSize(tester, const Size(360, 2400));
        await pumpAuthScreen(tester, screen, brightness: brightness);
        await _expectGuidelines(tester);
        handle.dispose();
      });
    }

    testWidgets('form errors, ${brightness.name}', (tester) async {
      final handle = tester.ensureSemantics();
      setWindowSize(tester, const Size(360, 2400));
      final l10n = lookupAppLocalizations(const Locale('en'));
      // Every field of the registration form empty, the documents not accepted.
      await pumpAuthScreen(
        tester,
        authScreen('register'),
        brightness: brightness,
      );
      await tester.tap(find.widgetWithText(FilledButton, l10n.registerSubmit));
      await tester.pumpAndSettle();
      expect(find.text(l10n.validationAcceptDocuments), findsOneWidget);
      await _expectGuidelines(tester);
      handle.dispose();
    });

    testWidgets('sign out of all devices dialog, ${brightness.name}', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      setWindowSize(tester, const Size(360, 800));
      final l10n = lookupAppLocalizations(const Locale('en'));
      await pumpAuthScreen(
        tester,
        authScreen('settings'),
        brightness: brightness,
      );
      // Settings is a lazily built list: scroll the button into view first.
      final signOutEverywhere = find.widgetWithText(
        FilledButton,
        l10n.settingsSignOutEverywhere,
      );
      await tester.scrollUntilVisible(
        signOutEverywhere,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(signOutEverywhere);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await _expectGuidelines(tester);
      handle.dispose();
    });

    testWidgets('design-system components, ${brightness.name}', (tester) async {
      final handle = tester.ensureSemantics();
      // Tall enough that every component is on screen: the guidelines skip what is not.
      setWindowSize(tester, const Size(420, 8000));
      await pumpThemed(
        tester,
        const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: ComponentCatalog(),
          ),
        ),
        brightness: brightness,
      );
      await _expectGuidelines(tester);
      handle.dispose();
    });
  }
}
