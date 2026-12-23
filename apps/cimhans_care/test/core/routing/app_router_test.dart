import 'package:cimhans_care/core/config/app_config.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/routing/app_router.dart';
import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/auth/welcome_page.dart';
import 'package:cimhans_care/features/shells/role_shell.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

/// Every path the route table registers, nested routes included.
Set<String> _registeredPaths(List<RouteBase> routes, [String parent = '']) {
  final paths = <String>{};
  for (final route in routes) {
    var prefix = parent;
    if (route is GoRoute) {
      prefix = route.path.startsWith('/')
          ? route.path
          : '${parent == '/' ? '' : parent}/${route.path}';
      paths.add(prefix);
    }
    paths.addAll(_registeredPaths(route.routes, prefix));
  }
  return paths;
}

void main() {
  group('route table', () {
    Set<String> pathsFor(AppConfig config) => _registeredPaths(
      buildRoutes(config: config, session: () => const SignedOut()),
    );

    test('has the welcome route and every destination of the three shells', () {
      final paths = pathsFor(devConfig);
      expect(paths, contains(AppPaths.welcome));
      for (final spec in RoleShellSpec.all) {
        expect(paths, contains(spec.morePath));
        for (final destination in <ShellDestination>[
          ...spec.primary,
          ...spec.more,
        ]) {
          expect(paths, contains(destination.path));
        }
      }
    });

    test('registers the developer tools in dev only', () {
      expect(
        pathsFor(devConfig),
        containsAll(<String>[AppPaths.devGallery, AppPaths.devDiagnostics]),
      );
      for (final config in <AppConfig>[stagingConfig, prodConfig]) {
        expect(
          pathsFor(config).where((path) => path.startsWith('/dev')),
          isEmpty,
          reason: config.environment.name,
        );
      }
    });

    test('has every signed-out screen and every step after signing in', () {
      for (final config in <AppConfig>[devConfig, stagingConfig, prodConfig]) {
        expect(
          pathsFor(config),
          containsAll(<String>{
            ...AppPaths.signedOutScreens,
            ...AppPaths.sessionSteps,
          }),
          reason: config.environment.name,
        );
      }
    });

    test('nothing outside the signed-out screens, the steps after signing in, '
        'the developer tools and the three areas', () {
      for (final path in pathsFor(devConfig)) {
        final allowed =
            path == AppPaths.root ||
            AppPaths.signedOutScreens.contains(path) ||
            AppPaths.sessionSteps.contains(path) ||
            path.startsWith('/dev/') ||
            AppPaths.areaOf(path) != null;
        expect(allowed, isTrue, reason: path);
      }
    });
  });

  group('navigation', () {
    testWidgets('signed out, the app opens the welcome screen', (tester) async {
      final router = await pumpRouterApp(
        tester,
        session: const SignedOut(),
        location: AppPaths.root,
      );
      expect(currentLocation(router), AppPaths.welcome);
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(find.byType(RoleShell), findsNothing);
    });

    testWidgets(
      'signed out, a deep link into a shell opens the welcome screen',
      (tester) async {
        final router = await pumpRouterApp(
          tester,
          session: const SignedOut(),
          location: '/admin/queues',
        );
        expect(currentLocation(router), AppPaths.welcome);
        expect(find.byType(RoleShell), findsNothing);
      },
    );

    for (final type in AccountType.values) {
      testWidgets('signed in as ${type.name}, / opens its own shell', (
        tester,
      ) async {
        final router = await pumpRouterApp(
          tester,
          session: SignedIn(accountType: type),
          location: AppPaths.root,
        );
        expect(currentLocation(router), AppPaths.homeOf(type));
        final shell = tester.widget<RoleShell>(find.byType(RoleShell));
        expect(shell.spec.accountType, type);
      });

      for (final other in AccountType.values.where((t) => t != type)) {
        testWidgets(
          'signed in as ${type.name}, a link into ${other.name} opens its own home',
          (tester) async {
            final router = await pumpRouterApp(
              tester,
              session: SignedIn(accountType: type),
              location: RoleShellSpec.of(other).primary.last.path,
            );
            expect(currentLocation(router), AppPaths.homeOf(type));
            expect(
              tester.widget<RoleShell>(find.byType(RoleShell)).spec.accountType,
              type,
            );
          },
        );
      }
    }

    testWidgets('an unknown address shows the not-found screen', (
      tester,
    ) async {
      await pumpRouterApp(
        tester,
        session: const SignedIn(accountType: AccountType.parent),
        location: '/parent/no-such-section',
      );
      expect(find.text("We couldn't find this."), findsOneWidget);
    });

    testWidgets('an admin section needing a missing permission leads to More', (
      tester,
    ) async {
      final router = await pumpRouterApp(
        tester,
        session: const SignedIn(accountType: AccountType.admin),
        location: '/admin/more/audit-log',
      );
      expect(currentLocation(router), RoleShellSpec.admin.morePath);
    });

    testWidgets('with the permission, the admin section opens', (tester) async {
      final router = await pumpRouterApp(
        tester,
        session: const SignedIn(
          accountType: AccountType.admin,
          permissions: <String>{Permissions.auditView},
        ),
        location: '/admin/more/audit-log',
      );
      expect(currentLocation(router), '/admin/more/audit-log');
      expect(find.text('Audit log'), findsWidgets);
    });

    testWidgets('More lists only the admin sections the user may open', (
      tester,
    ) async {
      await pumpRouterApp(
        tester,
        session: const SignedIn(
          accountType: AccountType.admin,
          permissions: <String>{Permissions.guardiansVerify},
        ),
        location: RoleShellSpec.admin.morePath,
      );
      expect(find.widgetWithText(ListTile, 'Guardians'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Settings'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Audit log'), findsNothing);
      expect(find.widgetWithText(ListTile, 'Billing'), findsNothing);
    });

    testWidgets('tapping a destination opens it and keeps the shell', (
      tester,
    ) async {
      setWindowSize(tester, const Size(360, 800));
      final router = await pumpRouterApp(
        tester,
        session: const SignedIn(accountType: AccountType.therapist),
        location: AppPaths.therapistHome,
      );
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(currentLocation(router), '/therapist/review');
      expect(find.byType(RoleShell), findsOneWidget);
    });
  });

  group("Android's back button", () {
    /// Records the app asking the system to close it (what the back button does on the
    /// first screen).
    List<String> recordSystemPops(WidgetTester tester) {
      final pops = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemNavigator.pop') {
            pops.add(call.method);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      return pops;
    }

    Future<void> pressBack(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    for (final type in AccountType.values) {
      final spec = RoleShellSpec.of(type);
      testWidgets(
        '${type.name}: a page closes, then the destination returns to the first, '
        'then the app closes',
        (tester) async {
          final pops = recordSystemPops(tester);
          final settings = spec.more.firstWhere(
            (destination) => destination.item == NavItem.settings,
          );
          final router = await pumpRouterApp(
            tester,
            session: SignedIn(accountType: type),
            location: settings.path,
          );

          await pressBack(tester);
          expect(currentLocation(router), spec.morePath);
          await pressBack(tester);
          expect(currentLocation(router), spec.homePath);
          expect(pops, isEmpty);

          await pressBack(tester);
          expect(currentLocation(router), spec.homePath);
          expect(pops, <String>['SystemNavigator.pop']);
        },
      );
    }

    testWidgets('a second destination returns to the first one', (
      tester,
    ) async {
      final pops = recordSystemPops(tester);
      final router = await pumpRouterApp(
        tester,
        session: const SignedIn(accountType: AccountType.therapist),
        location: '/therapist/review',
      );
      await pressBack(tester);
      expect(currentLocation(router), AppPaths.therapistHome);
      expect(pops, isEmpty);
    });
  });
}
