import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/core/routing/redirect.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:flutter_test/flutter_test.dart';

/// Follows redirects as go_router does, until a location is let through.
String _settle(Session session, String location) {
  var current = location;
  for (var hop = 0; hop < 5; hop++) {
    final next = redirectFor(session: session, location: Uri.parse(current));
    if (next == null) {
      return current;
    }
    current = next;
  }
  fail('redirect loop from $location');
}

/// Every route of each account type's area, from the shell definitions.
Map<AccountType, List<String>> _areaPaths() => <AccountType, List<String>>{
  for (final spec in RoleShellSpec.all)
    spec.accountType: <String>[
      for (final destination in spec.primary) destination.path,
      spec.morePath,
      for (final destination in spec.more) destination.path,
    ],
};

String? _redirect(Session session, String location) =>
    redirectFor(session: session, location: Uri.parse(location));

void main() {
  final areas = _areaPaths();

  test('every area has routes and they belong to their own account type', () {
    for (final MapEntry(key: type, value: paths) in areas.entries) {
      expect(paths, isNotEmpty);
      for (final path in paths) {
        expect(AppPaths.areaOf(path), type, reason: path);
      }
    }
  });

  group('signed out', () {
    const session = SignedOut();

    test('every route of every account type leads to /welcome', () {
      for (final paths in areas.values) {
        for (final path in paths) {
          expect(_redirect(session, path), AppPaths.welcome, reason: path);
        }
      }
    });

    test('/ leads to /welcome; /welcome itself is allowed', () {
      expect(_redirect(session, '/'), AppPaths.welcome);
      expect(_redirect(session, AppPaths.welcome), isNull);
    });

    test(
      'paths outside the areas are left to the router (dev tools, not found)',
      () {
        expect(_redirect(session, AppPaths.devGallery), isNull);
        expect(_redirect(session, '/no-such-page'), isNull);
      },
    );

    test('the signed-out screens are allowed', () {
      for (final path in AppPaths.signedOutScreens) {
        expect(_redirect(session, path), isNull, reason: path);
      }
      expect(_redirect(session, '/invitation?token=synthetic'), isNull);
    });

    test('the steps after signing in lead to /welcome', () {
      for (final path in AppPaths.sessionSteps.difference(<String>{
        AppPaths.loading,
      })) {
        expect(_redirect(session, path), AppPaths.welcome, reason: path);
      }
    });

    test('after a sign-in ended by itself, the way leads to /sign-in', () {
      const ended = SignedOut(ended: true);
      expect(_redirect(ended, AppPaths.parentHome), AppPaths.signIn);
      expect(_redirect(ended, '/'), AppPaths.signIn);
      expect(_redirect(ended, AppPaths.signIn), isNull);
      expect(_redirect(ended, AppPaths.welcome), isNull);
    });
  });

  group('loading', () {
    const session = SessionLoading();

    test('everything waits on /loading, which remembers the place', () {
      for (final location in <String>[
        '/',
        AppPaths.welcome,
        AppPaths.parentHome,
        '/admin/more/audit-log',
        '/invitation?token=synthetic',
      ]) {
        final target = _redirect(session, location);
        expect(target, AppPaths.loadingFor(Uri.parse(location)));
        expect(
          Uri.parse(target!).queryParameters['from'],
          location,
          reason: location,
        );
      }
      expect(_redirect(session, AppPaths.loading), isNull);
      expect(_redirect(session, '/loading?from=%2Fparent'), isNull);
    });

    test(
      'once known, the session continues where the navigation was going',
      () {
        final waiting = AppPaths.loadingFor(Uri.parse('/parent/activities'));
        expect(
          _settle(const SignedIn(accountType: AccountType.parent), waiting),
          '/parent/activities',
        );
        // Into another account type's area: the rules apply after loading as well.
        expect(
          _settle(const SignedIn(accountType: AccountType.admin), waiting),
          AppPaths.adminHome,
        );
        expect(_settle(const SignedOut(), waiting), AppPaths.welcome);
        final invitation = AppPaths.loadingFor(
          Uri.parse('/invitation?token=synthetic'),
        );
        expect(
          _settle(const SignedOut(), invitation),
          '/invitation?token=synthetic',
        );
        expect(
          _settle(const RegistrationRequired(), invitation),
          '/invitation?token=synthetic',
        );
      },
    );

    test('/loading never returns to another site or to itself', () {
      for (final from in <String>[
        'https://example.invalid/parent',
        '//example.invalid/parent',
        'parent',
        '/loading',
        '/loading?from=%2Fparent',
      ]) {
        final location = Uri(
          path: AppPaths.loading,
          queryParameters: <String, String>{'from': from},
        ).toString();
        expect(_redirect(const SignedOut(), location), '/', reason: from);
      }
      expect(_redirect(const SignedOut(), AppPaths.loading), '/');
    });
  });

  group('steps after signing in', () {
    final steps = <Session, String>{
      const EmailNotVerified(email: 'sample@example.com'): AppPaths.verifyEmail,
      const RegistrationRequired(): AppPaths.register,
      const SecondFactorSetupRequired(): AppPaths.secondFactor,
      const ConsentRequired(
        pendingDocumentIds: <String>{'synthetic-document'},
        language: api.Language.en,
      ): AppPaths.consents,
      const SessionFailed(ApiProblem.network): AppPaths.sessionError,
    };

    test('each has one screen, and every other place leads to it', () {
      for (final MapEntry(key: session, value: screen) in steps.entries) {
        expect(_redirect(session, screen), isNull, reason: screen);
        for (final location in <String>[
          '/',
          AppPaths.welcome,
          AppPaths.signIn,
          AppPaths.parentHome,
          AppPaths.therapistHome,
          AppPaths.adminHome,
          '/admin/more/settings',
          AppPaths.invitation,
          AppPaths.devGallery,
          '/no-such-page',
          ...AppPaths.sessionSteps.difference(<String>{
            screen,
            AppPaths.loading,
          }),
        ]) {
          final expected =
              session is RegistrationRequired && location == AppPaths.invitation
              ? null
              : screen;
          expect(
            _redirect(session, location),
            expected,
            reason: '${session.runtimeType} at $location',
          );
        }
      }
    });

    test('creating the account can also happen on /invitation', () {
      expect(
        _redirect(const RegistrationRequired(), '/invitation?token=synthetic'),
        isNull,
      );
      expect(
        _redirect(const EmailNotVerified(), '/invitation?token=synthetic'),
        AppPaths.verifyEmail,
      );
    });
  });

  for (final type in AccountType.values) {
    group('signed in as ${type.name}', () {
      final session = SignedIn(accountType: type);
      final home = AppPaths.homeOf(type);

      test('its own area is allowed', () {
        for (final path in areas[type]!) {
          expect(_redirect(session, path), isNull, reason: path);
        }
      });

      test('every route of the other account types leads to its own home', () {
        for (final MapEntry(key: other, value: paths) in areas.entries) {
          if (other == type) {
            continue;
          }
          for (final path in paths) {
            expect(_redirect(session, path), home, reason: path);
          }
        }
      });

      test('/ and /welcome lead to its own home', () {
        expect(_redirect(session, '/'), home);
        expect(_redirect(session, AppPaths.welcome), home);
      });

      test('the signed-out screens and the steps lead to its own home', () {
        for (final path in <String>{
          ...AppPaths.signedOutScreens,
          ...AppPaths.sessionSteps.difference(<String>{AppPaths.loading}),
        }) {
          expect(_redirect(session, path), home, reason: path);
        }
        expect(_redirect(session, '/invitation?token=synthetic'), home);
      });

      test('other spellings of another area cannot slip through', () {
        for (final other in AccountType.values.where((t) => t != type)) {
          final otherHome = AppPaths.homeOf(other);
          for (final spelling in <String>[
            '$otherHome/',
            '/$otherHome',
            '$home/..$otherHome',
            '/./${otherHome.substring(1)}',
            '/%${otherHome.codeUnitAt(1).toRadixString(16)}${otherHome.substring(2)}',
            '$otherHome?tab=1',
          ]) {
            expect(_redirect(session, spelling), home, reason: spelling);
          }
        }
      });
    });
  }

  group('normalisePath', () {
    test(
      'removes dot segments, duplicate and trailing slashes, and decodes',
      () {
        expect(normalisePath(''), '/');
        expect(normalisePath('/'), '/');
        expect(normalisePath('/parent/'), '/parent');
        expect(normalisePath('//parent//activities'), '/parent/activities');
        expect(normalisePath('/parent/../admin'), '/admin');
        expect(normalisePath('/../admin'), '/admin');
        expect(normalisePath('/%61dmin'), '/admin');
      },
    );

    test('keeps a malformed escape as written', () {
      expect(normalisePath('/%zz'), '/%zz');
    });
  });
}
