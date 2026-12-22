import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_api.dart';
import 'fake_auth_gateway.dart';
import 'test_app.dart';

/// A screen before the shell (or Settings), with the session it is shown for. Used by the
/// accessibility and golden tests.
final class AuthScreen {
  const AuthScreen(
    this.name,
    this.session,
    this.location, {
    this.settles = true,
  });

  final String name;
  final Session session;
  final String location;

  /// False for screens whose progress indicator never stops.
  final bool settles;
}

final List<AuthScreen> authScreens = <AuthScreen>[
  const AuthScreen('welcome_sign_in', SignedOut(), '/welcome'),
  const AuthScreen(
    'session_loading',
    SessionLoading(),
    '/loading',
    settles: false,
  ),
  const AuthScreen('sign_in', SignedOut(ended: true), '/sign-in'),
  const AuthScreen('sign_up', SignedOut(), '/sign-up'),
  const AuthScreen('reset_password', SignedOut(), '/reset-password'),
  const AuthScreen(
    'invitation',
    SignedOut(),
    '/invitation?token=synthetic-invitation-token',
  ),
  const AuthScreen(
    'verify_email',
    EmailNotVerified(email: 'sample.parent@example.com'),
    '/verify-email',
  ),
  const AuthScreen('register', RegistrationRequired(), '/register'),
  const AuthScreen(
    'invitation_accept',
    RegistrationRequired(),
    '/invitation?token=synthetic-invitation-token',
  ),
  const AuthScreen(
    'second_factor',
    SecondFactorSetupRequired(),
    '/second-factor',
  ),
  AuthScreen(
    'consents',
    ConsentRequired(
      pendingDocumentIds: <String>{requiredDocuments.last['id']! as String},
      language: api.Language.en,
    ),
    '/consents',
  ),
  const AuthScreen(
    'session_error',
    SessionFailed(
      ApiProblem(
        code: 'account_inactive',
        status: 401,
        requestId: 'synthetic-request-id',
      ),
    ),
    '/session-error',
  ),
  const AuthScreen(
    'settings',
    SignedIn(
      accountType: AccountType.parent,
      fullName: 'Sample Parent',
      email: 'sample.parent@example.com',
    ),
    '/parent/more/settings',
  ),
  const AuthScreen(
    'settings_second_factor',
    SignedIn(
      accountType: AccountType.parent,
      fullName: 'Sample Parent',
      email: 'sample.parent@example.com',
    ),
    '/parent/more/settings/second-factor',
  ),
];

AuthScreen authScreen(String name) =>
    authScreens.singleWhere((screen) => screen.name == name);

/// Pumps [screen] with the fake identity provider and an API that serves the two placeholder
/// documents.
Future<void> pumpAuthScreen(
  WidgetTester tester,
  AuthScreen screen, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) async {
  final backend = FakeApi()
    ..on(
      'GET',
      '/api/v1/consent-documents/current',
      FakeResponse.json(200, documentList(requiredDocuments)),
    );
  final auth = FakeAuthGateway();
  addTearDown(auth.close);
  await pumpRouterApp(
    tester,
    session: screen.session,
    location: screen.location,
    brightness: brightness,
    textScale: textScale,
    overrides: authAndApiOverrides(auth, backend),
    settle: screen.settles,
  );
}
