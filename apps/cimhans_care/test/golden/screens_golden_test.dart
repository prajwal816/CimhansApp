@Tags(<String>['golden'])
library;

import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

/// The signed-out welcome screen, the first screen of every build until sign-in exists (M02).
/// It is brand black in both themes, so only the light theme is captured.
void main() {
  for (final (width, height) in <(double, double)>[(360, 800), (1024, 768)]) {
    for (final textScale in <double>[1, 2]) {
      final name = 'welcome_w${width.toInt()}_x${textScale.toInt()}';
      testWidgets(name, (tester) async {
        setWindowSize(tester, Size(width, height));
        await pumpRouterApp(
          tester,
          session: const SignedOut(),
          location: AppPaths.welcome,
          textScale: textScale,
        );
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/screens/$name.png'),
        );
      });
    }
  }
}
