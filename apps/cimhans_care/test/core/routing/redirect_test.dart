import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/core/routing/redirect.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:flutter_test/flutter_test.dart';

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
