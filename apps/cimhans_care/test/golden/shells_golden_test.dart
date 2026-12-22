@Tags(<String>['golden'])
library;

import 'package:cimhans_care/core/routing/navigation.dart';
import 'package:cimhans_care/core/session/permissions.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

/// The three role shells at the widths of `docs/06-ui-spec.md` §5, light and dark, at text
/// scale 1.0 and 2.0. Regenerate with `flutter test --update-goldens test/golden` after an
/// intended visual change and review every changed image.
const List<(double, double)> _windowSizes = <(double, double)>[
  (360, 800),
  (768, 1024),
  (1024, 768),
  (1440, 900),
];

void main() {
  for (final spec in RoleShellSpec.all) {
    for (final (width, height) in _windowSizes) {
      for (final brightness in Brightness.values) {
        for (final textScale in <double>[1, 2]) {
          final name =
              '${spec.accountType.name}_w${width.toInt()}'
              '_${brightness.name}_x${textScale.toInt()}';
          testWidgets(name, (tester) async {
            setWindowSize(tester, Size(width, height));
            await pumpRouterApp(
              tester,
              session: SignedIn(
                accountType: spec.accountType,
                permissions: spec.accountType == AccountType.admin
                    ? Permissions.adminSections
                    : const <String>{},
              ),
              location: spec.homePath,
              brightness: brightness,
              textScale: textScale,
            );
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('goldens/shells/$name.png'),
            );
          });
        }
      }
    }
  }
}
