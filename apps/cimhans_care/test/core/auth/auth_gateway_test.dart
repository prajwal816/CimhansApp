import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/auth/firebase_auth_gateway.dart';
import 'package:cimhans_care/core/config/app_config.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('createAuthGateway', () {
    // Synthetic values. Under `flutter test` no Firebase platform code exists, as on a web page
    // whose web/firebase/ scripts failed to load, so Firebase never starts here.
    final withEmulator = AppConfig.parse(
      environment: 'dev',
      apiBaseUrl: 'http://localhost:3000',
      firebaseProjectId: 'demo-cimhans-care',
      firebaseApiKey: 'demo-api-key',
      firebaseAppId: '1:000000000000:web:0000000000000000000000',
      firebaseMessagingSenderId: '000000000000',
      authEmulatorHost: '127.0.0.1:9099',
    );
    final withoutEmulator = AppConfig.parse(
      environment: 'staging',
      apiBaseUrl: 'https://api.example.invalid',
      firebaseProjectId: 'sample-staging-project',
      firebaseApiKey: 'sample-api-key',
      firebaseAppId: '1:000000000000:web:0000000000000000000000',
      firebaseMessagingSenderId: '000000000000',
    );

    test('a build without Firebase settings cannot sign in', () async {
      final gateway = await createAuthGateway(devConfig);
      expect(gateway, isA<UnavailableAuthGateway>());
      expect(gateway.available, isFalse);
    });

    test('falls back to "unavailable" when Firebase cannot start', () async {
      final gateway = await createAuthGateway(withEmulator);
      expect(gateway, isA<UnavailableAuthGateway>());
    });

    test('with the emulator, web keeps its address for the next start, before Firebase starts', () async {
      // Without it, a browser that kept a sign-in would check it with Firebase's real servers.
      FirebaseAuth.persistWebEmulatorOrigin = false;
      await createAuthGateway(withEmulator);
      expect(FirebaseAuth.persistWebEmulatorOrigin, isTrue);
    });

    test(
      'without the emulator, no kept emulator address ever applies',
      () async {
        FirebaseAuth.persistWebEmulatorOrigin =
            true; // FlutterFire's default in debug builds
        final gateway = await createAuthGateway(withoutEmulator);
        expect(gateway, isA<UnavailableAuthGateway>());
        expect(FirebaseAuth.persistWebEmulatorOrigin, isFalse);
      },
    );
  });

  group('connectAuthEmulator', () {
    // FlutterFire replaces localhost and 127.0.0.1 with 10.0.2.2 on Android unless told not to.
    // A phone on USB reaches the emulator only at the configured address (adb reverse); an
    // Android emulator configured with 10.0.2.2 keeps that address too.
    for (final (configured, host) in <(String, String)>[
      ('127.0.0.1:9099', '127.0.0.1'),
      ('localhost:9099', 'localhost'),
      ('10.0.2.2:9099', '10.0.2.2'),
    ]) {
      test('uses $configured exactly as configured', () async {
        final auth = _RecordingAuth();
        await connectAuthEmulator(auth, configured);
        expect(auth.calls, <String>[
          'useAuthEmulator($host, 9099, automaticHostMapping: false)',
          'setSettings(appVerificationDisabledForTesting: true)',
        ]);
      });
    }
  });

  group('UnavailableAuthGateway', () {
    const gateway = UnavailableAuthGateway();
    final unavailable = isA<AuthFailure>().having(
      (failure) => failure.reason,
      'reason',
      AuthFailureReason.unavailable,
    );

    test('nobody is ever signed in and there is no token', () async {
      expect(gateway.currentAccount, isNull);
      expect(await gateway.accountChanges().toList(), <AuthAccount?>[null]);
      expect(await gateway.idToken(), isNull);
      expect(await gateway.reload(), isNull);
      await gateway.signOut();
    });

    test('every attempt to sign in or create a sign-in fails', () async {
      for (final attempt in <Future<Object?> Function()>[
        () => gateway.signIn(email: 'a@example.com', password: 'x'),
        () => gateway.createAccount(email: 'a@example.com', password: 'x'),
        gateway.sendEmailVerification,
        () => gateway.sendPasswordReset('a@example.com'),
        () => gateway.sendEnrolmentCode('+15555550100'),
        gateway.removeSecondFactors,
      ]) {
        await expectLater(attempt(), throwsA(unavailable));
      }
      expect(await gateway.secondFactors(), isEmpty);
    });
  });

  test('a second factor shows only the last four digits of its number', () {
    // Firebase gives the number in full or masked, depending on the platform and the call.
    expect(
      const EnrolledSecondFactor(phoneNumber: '+15555550100').ending,
      '0100',
    );
    expect(
      const EnrolledSecondFactor(phoneNumber: '+*******0100').ending,
      '0100',
    );
    expect(const EnrolledSecondFactor(phoneNumber: '+12').ending, '12');
  });

  test('Firebase error codes map to coarse reasons', () {
    const expected = <String, AuthFailureReason>{
      // A wrong password and an unknown address look the same: nobody can probe for accounts.
      'wrong-password': AuthFailureReason.invalidCredentials,
      'user-not-found': AuthFailureReason.invalidCredentials,
      'invalid-credential': AuthFailureReason.invalidCredentials,
      'invalid-login-credentials': AuthFailureReason.invalidCredentials,
      'email-already-in-use': AuthFailureReason.emailInUse,
      'weak-password': AuthFailureReason.weakPassword,
      'password-does-not-meet-requirements': AuthFailureReason.weakPassword,
      'invalid-email': AuthFailureReason.invalidEmail,
      'missing-email': AuthFailureReason.invalidEmail,
      'invalid-verification-code': AuthFailureReason.invalidCode,
      'invalid-verification-id': AuthFailureReason.invalidCode,
      'missing-verification-code': AuthFailureReason.invalidCode,
      'code-expired': AuthFailureReason.invalidCode,
      'session-expired': AuthFailureReason.invalidCode,
      'invalid-phone-number': AuthFailureReason.invalidPhoneNumber,
      'missing-phone-number': AuthFailureReason.invalidPhoneNumber,
      'too-many-requests': AuthFailureReason.tooManyRequests,
      'quota-exceeded': AuthFailureReason.tooManyRequests,
      'network-request-failed': AuthFailureReason.network,
      'user-disabled': AuthFailureReason.accountDisabled,
      'requires-recent-login': AuthFailureReason.signInAgain,
      'user-token-expired': AuthFailureReason.signInAgain,
      'user-mismatch': AuthFailureReason.signInAgain,
      'operation-not-allowed': AuthFailureReason.unavailable,
      'some-future-code': AuthFailureReason.unavailable,
    };
    expected.forEach((code, reason) {
      expect(FirebaseAuthGateway.reasonFor(code), reason, reason: code);
    });
  });
}

/// Records how the app points Firebase Auth at the emulator; no other member is used here.
final class _RecordingAuth extends Fake implements FirebaseAuth {
  final List<String> calls = <String>[];

  @override
  Future<void> useAuthEmulator(
    String host,
    int port, {
    bool automaticHostMapping = true,
  }) async {
    calls.add(
      'useAuthEmulator($host, $port, automaticHostMapping: $automaticHostMapping)',
    );
  }

  @override
  Future<void> setSettings({
    bool appVerificationDisabledForTesting = false,
    String? userAccessGroup,
    bool migrateCurrentUser = false,
    String? phoneNumber,
    String? smsCode,
    bool? forceRecaptchaFlow,
  }) async {
    calls.add(
      'setSettings(appVerificationDisabledForTesting: $appVerificationDisabledForTesting)',
    );
  }
}
