import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/session/permissions.dart';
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
    this.script,
  });

  final String name;
  final Session session;
  final String location;

  /// False for screens whose progress indicator never stops.
  final bool settles;

  /// Further answers of the fake API that the screen needs.
  final void Function(FakeApi api)? script;
}

const String _privacyRequests = '/api/v1/me/privacy-requests';

/// A parent's session with the permissions the app's Settings use.
const SignedIn _parentWithPrivacy = SignedIn(
  accountType: AccountType.parent,
  permissions: <String>{Permissions.privacySubmitOwn},
  fullName: 'Sample Parent',
  email: 'sample.parent@example.com',
);

void _privacyHistory(FakeApi api) => api.on(
  'GET',
  _privacyRequests,
  FakeResponse.json(200, privacyRequestPage(samplePrivacyRequests)),
);

void _noPrivacyRequests(FakeApi api) => api.on(
  'GET',
  _privacyRequests,
  FakeResponse.json(200, privacyRequestPage(const <Map<String, Object?>>[])),
);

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
  const AuthScreen('settings', _parentWithPrivacy, '/parent/more/settings'),
  const AuthScreen(
    'settings_second_factor',
    SignedIn(
      accountType: AccountType.parent,
      fullName: 'Sample Parent',
      email: 'sample.parent@example.com',
    ),
    '/parent/more/settings/second-factor',
  ),
  const AuthScreen(
    'privacy_requests',
    _parentWithPrivacy,
    '/parent/more/settings/privacy-requests',
    script: _privacyHistory,
  ),
  const AuthScreen(
    'privacy_requests_empty',
    _parentWithPrivacy,
    '/parent/more/settings/privacy-requests',
    script: _noPrivacyRequests,
  ),
  const AuthScreen(
    'privacy_request_new',
    _parentWithPrivacy,
    '/parent/more/settings/privacy-requests/new',
    script: _noPrivacyRequests,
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
  screen.script?.call(backend);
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
