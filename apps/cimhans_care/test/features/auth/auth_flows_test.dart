import 'package:cimhans_care/app.dart';
import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/routing/app_router.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';
import '../../helpers/fake_auth_gateway.dart';
import '../../helpers/test_app.dart';

// The screens before the shell, driven as a person would, against the fake identity provider
// and the fake API: what is sent, and where each answer leads. Synthetic people only.

final AppLocalizations l10n = lookupAppLocalizations(const Locale('en'));

const String _me = '/api/v1/me';
const String _documents = '/api/v1/consent-documents/current';
const String _registerParent = '/api/v1/auth/register-parent';
const String _acceptInvitation = '/api/v1/auth/accept-invitation';
const String _acceptConsents = '/api/v1/me/consents';
const String _signOutEverywhere = '/api/v1/me/sign-out-everywhere';

/// A fictional number (the 555-01xx range is reserved for fiction), as in the backend's tests.
const String _phoneTyped = '+1 555 555-0100';
const String _phone = '+15555550100';

const AuthAccount _verified = AuthAccount(
  uid: 'synthetic-uid',
  email: 'sample.parent@example.com',
  emailVerified: true,
);

final class _Harness {
  _Harness(this.tester, this.container);

  final WidgetTester tester;
  final ProviderContainer container;

  String get location => currentLocation(container.read(routerProvider));

  Session get session => container.read(sessionProvider);

  Future<void> go(String location) async {
    container.read(routerProvider).go(location);
    await tester.pumpAndSettle();
  }

  Future<void> enter(String label, String text) async {
    final field = find.widgetWithText(TextField, label);
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await tester.pump();
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapFilled(String label) =>
      tap(find.widgetWithText(FilledButton, label));

  Future<void> tapOutlined(String label) =>
      tap(find.widgetWithText(OutlinedButton, label));

  Future<void> tapText(String label) =>
      tap(find.widgetWithText(TextButton, label));

  Future<void> acceptDocuments() =>
      tap(find.widgetWithText(CheckboxListTile, l10n.documentsAccept));
}

Future<_Harness> _start(
  WidgetTester tester,
  AuthGateway auth,
  FakeApi backend,
) async {
  setWindowSize(tester, const Size(400, 900));
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakeBackendOverrides(auth, backend),
      child: const CimhansCareApp(),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(
    tester,
    ProviderScope.containerOf(tester.element(find.byType(CimhansCareApp))),
  );
}

void main() {
  late FakeApi backend;
  late FakeAuthGateway auth;

  setUp(() {
    backend = FakeApi()
      ..on(
        'GET',
        _documents,
        FakeResponse.json(200, documentList(requiredDocuments)),
      );
    auth = FakeAuthGateway();
  });

  tearDown(() => auth.close());

  group('welcome', () {
    testWidgets(
      'with sign-in: sign in or create a parent account; no role choice',
      (tester) async {
        final app = await _start(tester, auth, backend);
        expect(app.location, '/welcome');
        expect(find.text(l10n.welcomeSignInBody), findsOneWidget);
        expect(find.text(l10n.welcomeStaffNote), findsOneWidget);
        expect(find.text(l10n.welcomeBody), findsNothing);
        await app.tapOutlined(l10n.welcomeCreateAccount);
        expect(app.location, '/sign-up');
        await app.tapText(l10n.signUpHaveSignIn);
        expect(app.location, '/sign-in');
      },
    );

    testWidgets('a build without sign-in says so and offers nothing to tap', (
      tester,
    ) async {
      final app = await _start(tester, const UnavailableAuthGateway(), backend);
      expect(app.location, '/welcome');
      expect(find.text(l10n.welcomeBody), findsOneWidget);
      expect(find.text(l10n.welcomeSignIn), findsNothing);
      expect(find.text(l10n.welcomeCreateAccount), findsNothing);
      expect(backend.requests, isEmpty);
    });
  });

  group('a parent', () {
    testWidgets(
      'signs up, verifies the address, registers and reaches the parent home',
      (tester) async {
        backend
          ..on('GET', _me, FakeResponse.problem(403, 'registration_required'))
          ..on(
            'POST',
            _registerParent,
            FakeResponse.json(201, meBody(fullName: 'Sample Parent')),
          );
        final app = await _start(tester, auth, backend);
        await app.tapOutlined(l10n.welcomeCreateAccount);

        // The form checks its fields before anything is sent.
        await app.enter(l10n.emailLabel, 'not an address');
        await app.enter(l10n.passwordLabel, 'short');
        await app.tapFilled(l10n.signUpSubmit);
        expect(find.text(l10n.validationEmail), findsOneWidget);
        expect(find.text(l10n.validationPasswordLength), findsOneWidget);
        expect(auth.calls, isNot(contains('createAccount')));

        await app.enter(l10n.emailLabel, ' sample.parent@example.com ');
        await app.enter(l10n.passwordLabel, 'synthetic-password');
        await app.tapFilled(l10n.signUpSubmit);
        expect(
          auth.calls,
          containsAllInOrder(<String>[
            'createAccount',
            'sendEmailVerification',
          ]),
        );
        expect(app.location, '/verify-email');
        expect(
          find.text(l10n.verifyEmailSentTo(email: 'sample.parent@example.com')),
          findsOneWidget,
        );
        // Nothing was asked of the API before the address is verified.
        expect(backend.requestsTo('GET', _me), isEmpty);

        // Not opened yet.
        await app.tapFilled(l10n.verifyEmailContinue);
        expect(find.text(l10n.verifyEmailNotYet), findsOneWidget);
        expect(app.location, '/verify-email');

        auth.verifiedOnReload = true;
        await app.tapFilled(l10n.verifyEmailContinue);
        expect(app.location, '/register');
        expect(
          backend.requestsTo('GET', _documents).single.query,
          <String, String>{'language': 'en'},
        );
        // Placeholder documents say so.
        expect(find.text(l10n.documentsPlaceholderTitle), findsNWidgets(2));

        // Missing details and acceptance are named; nothing is sent.
        await app.tapFilled(l10n.registerSubmit);
        expect(find.text(l10n.validationFullName), findsOneWidget);
        expect(find.text(l10n.validationMobileNumber), findsOneWidget);
        expect(find.text(l10n.validationAcceptDocuments), findsOneWidget);
        expect(backend.requestsTo('POST', _registerParent), isEmpty);

        await app.enter(l10n.registerFullNameLabel, '  Sample Parent ');
        await app.enter(l10n.mobileNumberLabel, _phoneTyped);
        await app.acceptDocuments();
        await app.tapFilled(l10n.registerSubmit);

        final request = backend.requestsTo('POST', _registerParent).single;
        expect(request.authorization, 'Bearer ${FakeAuthGateway.token}');
        expect(request.body, <String, Object?>{
          'fullName': 'Sample Parent',
          'phoneE164': _phone,
          'preferredLanguage': 'en',
          'acceptedConsentDocumentIds': <String>[
            for (final document in requiredDocuments) document['id']! as String,
          ],
        });
        expect(app.location, '/parent');
        expect(
          app.session,
          isA<SignedIn>().having(
            (s) => s.accountType,
            'type',
            AccountType.parent,
          ),
        );
      },
    );

    testWidgets('documents changed meanwhile: told, and shown again', (
      tester,
    ) async {
      final updated = documentBody(
        '00000000-0000-4000-8000-0000000000d3',
        title: 'Sample privacy notice',
        version: 2,
      );
      backend
        ..on('GET', _me, FakeResponse.problem(403, 'registration_required'))
        ..on(
          'POST',
          _registerParent,
          FakeResponse.problem(409, 'consents_outdated'),
        )
        ..on(
          'GET',
          _documents,
          FakeResponse.json(
            200,
            documentList(<Map<String, Object?>>[
              updated,
              requiredDocuments.last,
            ]),
          ),
        );
      auth.emit(_verified);
      final app = await _start(tester, auth, backend);
      expect(app.location, '/register');
      await app.enter(l10n.registerFullNameLabel, 'Sample Parent');
      await app.enter(l10n.mobileNumberLabel, _phoneTyped);
      await app.acceptDocuments();
      await app.tapFilled(l10n.registerSubmit);
      expect(find.text(l10n.documentsChanged), findsOneWidget);
      expect(find.text(l10n.documentsVersion(version: '2')), findsOneWidget);
      // The new versions have to be accepted again.
      final box = tester.widget<CheckboxListTile>(
        find.byType(CheckboxListTile),
      );
      expect(box.value, isFalse);
      expect(app.location, '/register');
    });

    testWidgets('without published documents, registration is not open', (
      tester,
    ) async {
      backend
        ..only(
          'GET',
          _documents,
          FakeResponse.json(200, documentList(const <Map<String, Object?>>[])),
        )
        ..on('GET', _me, FakeResponse.problem(403, 'registration_required'));
      auth.emit(_verified);
      final app = await _start(tester, auth, backend);
      expect(find.text(l10n.registerUnavailable), findsOneWidget);
      final submit = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, l10n.registerSubmit),
      );
      expect(submit.onPressed, isNull);
      expect(app.location, '/register');
    });
  });

  group('signing in', () {
    testWidgets('a wrong password is named; nothing else is revealed', (
      tester,
    ) async {
      auth.failNext['signIn'] = const AuthFailure(
        AuthFailureReason.invalidCredentials,
      );
      final app = await _start(tester, auth, backend);
      await app.tapFilled(l10n.welcomeSignIn);
      await app.enter(l10n.emailLabel, 'sample.person@example.com');
      await app.enter(l10n.passwordLabel, 'synthetic-wrong-password');
      await app.tapFilled(l10n.signInSubmit);
      expect(find.text(l10n.authFailureInvalidCredentials), findsOneWidget);
      expect(app.location, '/sign-in');
      expect(backend.requests, isEmpty);
    });

    testWidgets(
      'staff enter the code sent by text message, then reach their shell',
      (tester) async {
        auth.secondFactorHint = '+*******0100';
        backend.on(
          'GET',
          _me,
          FakeResponse.json(
            200,
            meBody(
              accountType: 'therapist',
              mfaRequired: true,
              mfaSatisfied: true,
            ),
          ),
        );
        final app = await _start(tester, auth, backend);
        await app.tapFilled(l10n.welcomeSignIn);
        await app.enter(l10n.emailLabel, 'sample.person@example.com');
        await app.enter(l10n.passwordLabel, 'synthetic-password');
        await app.tapFilled(l10n.signInSubmit);

        expect(find.text(l10n.signInCodeTitle), findsOneWidget);
        expect(
          find.text(l10n.signInCodeSentTo(phone: '+*******0100')),
          findsOneWidget,
        );
        expect(auth.calls, contains('sendSignInCode'));

        await app.enter(l10n.codeLabel, '12');
        await app.tapFilled(l10n.signInCodeSubmit);
        expect(find.text(l10n.validationCode), findsOneWidget);

        await app.enter(l10n.codeLabel, '000000');
        await app.tapFilled(l10n.signInCodeSubmit);
        expect(find.text(l10n.authFailureInvalidCode), findsOneWidget);
        expect(app.location, '/sign-in');

        await app.enter(l10n.codeLabel, FakeAuthGateway.smsCode);
        await app.tapFilled(l10n.signInCodeSubmit);
        expect(app.location, '/therapist');
      },
    );

    testWidgets(
      'a sign-in that ended elsewhere leads to sign-in, with a notice',
      (tester) async {
        backend.on(
          'GET',
          _me,
          FakeResponse.problem(401, 'authentication_required'),
        );
        auth.emit(_verified);
        final app = await _start(tester, auth, backend);
        expect(app.location, '/sign-in');
        expect(find.text(l10n.signInEnded), findsOneWidget);
        expect(auth.currentAccount, isNull);
      },
    );

    testWidgets(
      'password reset answers the same whether or not the address has a sign-in',
      (tester) async {
        final app = await _start(tester, auth, backend);
        await app.go('/reset-password');
        await app.enter(l10n.emailLabel, 'sample.unknown@example.com');
        auth.failNext['sendPasswordReset'] = const AuthFailure(
          AuthFailureReason.invalidCredentials,
        );
        await app.tapFilled(l10n.resetPasswordSubmit);
        expect(find.text(l10n.resetPasswordSent), findsOneWidget);

        auth.failNext['sendPasswordReset'] = const AuthFailure(
          AuthFailureReason.network,
        );
        await app.tapFilled(l10n.resetPasswordSubmit);
        expect(find.text(l10n.resetPasswordSent), findsNothing);
        expect(find.text(l10n.authFailureNetwork), findsOneWidget);
      },
    );
  });

  group('a staff invitation', () {
    const token = 'synthetic-invitation-token';

    testWidgets(
      'leads through sign-up and verification, then the second factor, to the shell',
      (tester) async {
        backend
          ..on('GET', _me, FakeResponse.problem(403, 'registration_required'))
          ..on(
            'GET',
            _me,
            FakeResponse.json(
              200,
              meBody(
                accountType: 'therapist',
                mfaRequired: true,
                mfaSatisfied: true,
              ),
            ),
          )
          ..on(
            'POST',
            _acceptInvitation,
            FakeResponse.json(
              201,
              meBody(accountType: 'therapist', mfaRequired: true),
            ),
          );
        final app = await _start(tester, auth, backend);
        await app.go('/invitation?token=$token');
        expect(find.text(l10n.invitationBody), findsOneWidget);
        expect(app.container.read(pendingInvitationProvider), token);

        await app.tapFilled(l10n.invitationCreateSignIn);
        expect(find.text(l10n.signUpInvitedTitle), findsOneWidget);
        await app.enter(l10n.emailLabel, 'sample.therapist@example.com');
        await app.enter(l10n.passwordLabel, 'synthetic-password');
        await app.tapFilled(l10n.signUpSubmit);
        expect(app.location, '/verify-email');

        auth.verifiedOnReload = true;
        await app.tapFilled(l10n.verifyEmailContinue);
        // With the invitation remembered, creating the account means accepting it: no parent form.
        expect(app.location, '/register');
        expect(find.text(l10n.invitationAcceptBody), findsOneWidget);
        expect(find.text(l10n.registerFullNameLabel), findsNothing);

        await app.acceptDocuments();
        await app.tapFilled(l10n.invitationAccept);
        final request = backend.requestsTo('POST', _acceptInvitation).single;
        expect(request.body, <String, Object?>{
          'token': token,
          'preferredLanguage': 'en',
          'acceptedConsentDocumentIds': <String>[
            for (final document in requiredDocuments) document['id']! as String,
          ],
        });
        expect(app.container.read(pendingInvitationProvider), isNull);
        expect(app.location, '/second-factor');

        await app.enter(l10n.mobileNumberLabel, '5555550100');
        await app.tapFilled(l10n.secondFactorSendCode);
        expect(find.text(l10n.validationMobileNumber), findsOneWidget);
        expect(auth.calls, isNot(contains('sendEnrolmentCode')));

        await app.enter(l10n.mobileNumberLabel, _phoneTyped);
        await app.tapFilled(l10n.secondFactorSendCode);
        expect(
          find.text(l10n.secondFactorCodeSentTo(phone: _phone)),
          findsOneWidget,
        );

        await app.enter(l10n.codeLabel, '000000');
        await app.tapFilled(l10n.secondFactorConfirm);
        expect(find.text(l10n.authFailureInvalidCode), findsOneWidget);
        expect(app.location, '/second-factor');

        await app.enter(l10n.codeLabel, FakeAuthGateway.smsCode);
        await app.tapFilled(l10n.secondFactorConfirm);
        expect(auth.calls, contains('enrolPhone'));
        expect(app.location, '/therapist');
        expect(backend.requestsTo('GET', _me), hasLength(2));
      },
    );

    testWidgets('an invalid or used invitation is named', (tester) async {
      backend
        ..on('GET', _me, FakeResponse.problem(403, 'registration_required'))
        ..on(
          'POST',
          _acceptInvitation,
          FakeResponse.problem(404, 'invitation_invalid'),
        );
      auth.emit(_verified);
      final app = await _start(tester, auth, backend);
      await app.go('/invitation?token=$token');
      expect(find.text(l10n.invitationAcceptBody), findsOneWidget);
      await app.acceptDocuments();
      await app.tapFilled(l10n.invitationAccept);
      expect(find.text(l10n.invitationInvalid), findsOneWidget);
      expect(app.session, isA<RegistrationRequired>());
    });

    testWidgets('a link without its token says so', (tester) async {
      final app = await _start(tester, auth, backend);
      await app.go('/invitation');
      expect(find.text(l10n.invitationMissingToken), findsOneWidget);
      expect(find.text(l10n.invitationCreateSignIn), findsNothing);
    });
  });

  group('after signing in', () {
    testWidgets(
      'new documents: exactly the pending ones are shown and accepted',
      (tester) async {
        final pending = requiredDocuments.last;
        backend
          ..on(
            'GET',
            _me,
            FakeResponse.json(
              200,
              meBody(
                pendingConsents: <Map<String, Object?>>[
                  documentSummary(pending),
                ],
              ),
            ),
          )
          ..on('POST', _acceptConsents, FakeResponse.json(200, meBody()));
        auth.emit(_verified);
        final app = await _start(tester, auth, backend);
        expect(app.location, '/consents');
        expect(find.text(pending['title']! as String), findsOneWidget);
        expect(
          find.text(requiredDocuments.first['title']! as String),
          findsNothing,
        );

        await app.tapFilled(l10n.consentsSubmit);
        expect(find.text(l10n.validationAcceptDocuments), findsOneWidget);
        expect(backend.requestsTo('POST', _acceptConsents), isEmpty);

        await app.acceptDocuments();
        await app.tapFilled(l10n.consentsSubmit);
        expect(
          backend.requestsTo('POST', _acceptConsents).single.body,
          <String, Object?>{
            'consentDocumentIds': <String>[pending['id']! as String],
          },
        );
        expect(app.location, '/parent');
      },
    );

    testWidgets(
      'an inactive account is named; trying again looks it up again',
      (tester) async {
        backend
          ..on('GET', _me, FakeResponse.problem(401, 'account_inactive'))
          ..on('GET', _me, FakeResponse.json(200, meBody()));
        auth.emit(_verified);
        final app = await _start(tester, auth, backend);
        expect(app.location, '/session-error');
        expect(find.text(l10n.sessionErrorInactive), findsOneWidget);
        // The reference lets support find the request in the server log.
        expect(
          find.text(l10n.errorReference(requestId: 'synthetic-request-id')),
          findsOneWidget,
        );
        await app.tapFilled(l10n.actionRetry);
        expect(app.location, '/parent');
      },
    );
  });

  group('settings', () {
    Future<_Harness> openSettings(WidgetTester tester) async {
      backend.on(
        'GET',
        _me,
        FakeResponse.json(200, meBody(fullName: 'Sample Parent')),
      );
      auth.emit(_verified);
      final app = await _start(tester, auth, backend);
      expect(app.location, '/parent');
      await app.go('/parent/more/settings');
      expect(
        find.text(l10n.settingsSignedInAs(name: 'Sample Parent')),
        findsOneWidget,
      );
      expect(find.text('sample.parent@example.com'), findsOneWidget);
      return app;
    }

    testWidgets('sign out ends the session on this device', (tester) async {
      final app = await openSettings(tester);
      await app.tapOutlined(l10n.actionSignOut);
      expect(auth.calls.last, 'signOut');
      expect(app.location, '/welcome');
      expect(backend.requestsTo('POST', _signOutEverywhere), isEmpty);
    });

    testWidgets(
      'sign out of all devices asks first; cancelling changes nothing',
      (tester) async {
        final app = await openSettings(tester);
        await app.tapFilled(l10n.settingsSignOutEverywhere);
        expect(
          find.text(l10n.settingsSignOutEverywhereMessage),
          findsOneWidget,
        );
        await app.tapText(l10n.actionCancel);
        expect(backend.requestsTo('POST', _signOutEverywhere), isEmpty);
        expect(app.location, '/parent/more/settings');
      },
    );

    testWidgets('sign out of all devices: the API, then this device', (
      tester,
    ) async {
      backend.on('POST', _signOutEverywhere, const FakeResponse.noContent());
      final app = await openSettings(tester);
      await app.tapFilled(l10n.settingsSignOutEverywhere);
      await app.tapFilled(l10n.settingsSignOutEverywhereConfirm);
      expect(
        backend.requestsTo('POST', _signOutEverywhere).single.authorization,
        'Bearer ${FakeAuthGateway.token}',
      );
      expect(auth.calls.last, 'signOut');
      expect(app.location, '/welcome');
    });

    testWidgets(
      'sign out of all devices without a connection says so and stays',
      (tester) async {
        backend.on('POST', _signOutEverywhere, const FakeResponse.network());
        final app = await openSettings(tester);
        await app.tapFilled(l10n.settingsSignOutEverywhere);
        await app.tapFilled(l10n.settingsSignOutEverywhereConfirm);
        expect(find.text(l10n.problemNetwork), findsOneWidget);
        expect(auth.calls, isNot(contains('signOut')));
        expect(app.location, '/parent/more/settings');
      },
    );

    testWidgets(
      'a parent may add a second step: the number, its code, then Settings shows it',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final app = await openSettings(tester);
        expect(find.text(l10n.settingsSecondFactorOff), findsOneWidget);
        // The heading is read as a heading on its own, not together with the text below it.
        expect(
          tester.getSemantics(find.text(l10n.settingsSecondFactorHeading)),
          isSemantics(isHeader: true, label: l10n.settingsSecondFactorHeading),
        );
        await app.tapOutlined(l10n.settingsSecondFactorAdd);
        expect(app.location, '/parent/more/settings/second-factor');
        expect(
          tester.getSemantics(find.text(l10n.secondFactorTitle)),
          isSemantics(isHeader: true, label: l10n.secondFactorTitle),
        );
        semantics.dispose();
        await app.tapText(l10n.actionCancel);
        expect(app.location, '/parent/more/settings');

        await app.tapOutlined(l10n.settingsSecondFactorAdd);
        expect(find.text(l10n.secondFactorOptionalBody), findsOneWidget);
        await app.enter(l10n.mobileNumberLabel, _phoneTyped);
        await app.tapFilled(l10n.secondFactorSendCode);
        await app.enter(l10n.codeLabel, '000000');
        await app.tapFilled(l10n.secondFactorConfirm);
        expect(find.text(l10n.authFailureInvalidCode), findsOneWidget);
        expect(auth.enrolledFactors, isEmpty);

        await app.enter(l10n.codeLabel, FakeAuthGateway.smsCode);
        await app.tapFilled(l10n.secondFactorConfirm);
        expect(auth.enrolledFactors, <EnrolledSecondFactor>[
          const EnrolledSecondFactor(phoneNumber: _phone),
        ]);
        expect(app.location, '/parent/more/settings');
        expect(
          find.text(l10n.settingsSecondFactorOn(ending: '0100')),
          findsOneWidget,
        );
        expect(find.text(l10n.settingsSecondFactorRemove), findsOneWidget);
        // Only the identity provider keeps the number; the API is not asked.
        expect(backend.requestsTo('GET', _me), hasLength(1));
      },
    );

    testWidgets(
      'a parent removes the second step only after confirming; an old sign-in must sign in again',
      (tester) async {
        auth.enrolledFactors.add(
          const EnrolledSecondFactor(phoneNumber: _phone),
        );
        final app = await openSettings(tester);
        expect(
          find.text(l10n.settingsSecondFactorOn(ending: '0100')),
          findsOneWidget,
        );
        await app.tapOutlined(l10n.settingsSecondFactorRemove);
        expect(
          find.text(l10n.settingsSecondFactorRemoveMessage),
          findsOneWidget,
        );
        await app.tapText(l10n.actionCancel);
        expect(auth.calls, isNot(contains('removeSecondFactors')));

        auth.failNext['removeSecondFactors'] = const AuthFailure(
          AuthFailureReason.signInAgain,
        );
        await app.tapOutlined(l10n.settingsSecondFactorRemove);
        await app.tapFilled(l10n.settingsSecondFactorRemoveConfirm);
        expect(find.text(l10n.authFailureSignInAgain), findsOneWidget);
        expect(auth.enrolledFactors, hasLength(1));

        await app.tapOutlined(l10n.settingsSecondFactorRemove);
        await app.tapFilled(l10n.settingsSecondFactorRemoveConfirm);
        expect(auth.enrolledFactors, isEmpty);
        expect(find.text(l10n.authFailureSignInAgain), findsNothing);
        expect(find.text(l10n.settingsSecondFactorOff), findsOneWidget);
        expect(find.text(l10n.settingsSecondFactorAdd), findsOneWidget);
      },
    );

    testWidgets(
      'when removing the second step ends the sign-in, the welcome screen follows',
      (tester) async {
        auth
          ..enrolledFactors.add(const EnrolledSecondFactor(phoneNumber: _phone))
          ..signOutOnFactorRemoval = true;
        final app = await openSettings(tester);
        await app.tapOutlined(l10n.settingsSecondFactorRemove);
        await app.tapFilled(l10n.settingsSecondFactorRemoveConfirm);
        expect(app.location, '/welcome');
      },
    );

    testWidgets(
      'staff see their second step but cannot remove it or open the parent set-up',
      (tester) async {
        auth.enrolledFactors.add(
          const EnrolledSecondFactor(phoneNumber: '+15555550124'),
        );
        backend.on(
          'GET',
          _me,
          FakeResponse.json(
            200,
            meBody(
              accountType: 'therapist',
              mfaRequired: true,
              mfaSatisfied: true,
              fullName: 'Sample Therapist',
              email: 'sample.therapist@example.com',
            ),
          ),
        );
        auth.emit(_verified);
        final app = await _start(tester, auth, backend);
        expect(app.location, '/therapist');
        await app.go('/therapist/more/settings');
        expect(
          find.text(l10n.settingsSecondFactorOn(ending: '0124')),
          findsOneWidget,
        );
        expect(find.text(l10n.settingsSecondFactorStaff), findsOneWidget);
        expect(find.text(l10n.settingsSecondFactorRemove), findsNothing);
        expect(find.text(l10n.settingsSecondFactorAdd), findsNothing);

        for (final location in <String>[
          '/therapist/more/settings/second-factor',
          '/parent/more/settings/second-factor',
        ]) {
          await app.go(location);
          expect(find.text(l10n.secondFactorOptionalBody), findsNothing);
          expect(find.text(l10n.mobileNumberLabel), findsNothing);
        }
      },
    );

    testWidgets('when the second step cannot be read, Settings says so', (
      tester,
    ) async {
      auth.failNext['secondFactors'] = const AuthFailure(
        AuthFailureReason.network,
      );
      await openSettings(tester);
      expect(find.text(l10n.authFailureNetwork), findsOneWidget);
      expect(find.text(l10n.settingsSecondFactorAdd), findsNothing);
      expect(find.text(l10n.settingsSecondFactorRemove), findsNothing);
    });
  });
}
