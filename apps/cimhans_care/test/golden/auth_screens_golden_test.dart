@Tags(<String>['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/auth_screens.dart';
import '../helpers/test_app.dart';

/// The screens before the shell, and Settings with its privacy requests, with the fake identity
/// provider and the placeholder documents: every screen on a phone, the main ones also with large text, on a
/// wide window and in the dark theme. The welcome and loading screens are brand black in both
/// themes.
void main() {
  for (final screen in authScreens) {
    _golden(screen);
  }
  for (final name in <String>[
    'sign_in',
    'register',
    'second_factor',
    'privacy_requests',
    'privacy_request_new',
  ]) {
    _golden(authScreen(name), textScale: 2);
  }
  for (final name in <String>[
    'welcome_sign_in',
    'sign_in',
    'register',
    'privacy_requests',
  ]) {
    _golden(authScreen(name), width: 1024, height: 768);
  }
  for (final name in <String>[
    'sign_in',
    'consents',
    'settings',
    'privacy_requests',
    'privacy_request_new',
  ]) {
    _golden(authScreen(name), brightness: Brightness.dark);
  }
}

void _golden(
  AuthScreen screen, {
  double width = 360,
  double height = 800,
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) {
  final name =
      '${screen.name}_w${width.toInt()}_${brightness.name}_x${textScale.toInt()}';
  testWidgets(name, (tester) async {
    setWindowSize(tester, Size(width, height));
    await pumpAuthScreen(
      tester,
      screen,
      brightness: brightness,
      textScale: textScale,
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/auth/$name.png'),
    );
  });
}
