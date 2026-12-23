import 'dart:async';

import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/config/app_config.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Connects to the configured Firebase project; with `dev`, to the Auth emulator. Returns the
/// unavailable gateway when the build has no Firebase project or Firebase cannot start (on web,
/// for example, when web/firebase/ could not be loaded).
Future<AuthGateway> createAuthGateway(AppConfig config) async {
  final firebase = config.firebase;
  if (firebase == null) {
    return const UnavailableAuthGateway();
  }
  final emulator = firebase.authEmulatorHost;
  // On web, Firebase restores a kept sign-in while Firebase.initializeApp runs, before
  // useAuthEmulator below can apply. Only an emulator address kept from the previous start (in
  // the browser's local storage; an address, not a token) is in time; without it the restored
  // sign-in would be checked with Firebase's real servers. Off without the emulator, so that a
  // kept address never applies to such a build (FlutterFire's default is on in debug builds).
  FirebaseAuth.persistWebEmulatorOrigin = emulator != null;
  try {
    final app = await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: firebase.apiKey,
        appId: firebase.appId,
        messagingSenderId: firebase.messagingSenderId,
        projectId: firebase.projectId,
      ),
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    if (emulator != null) {
      await connectAuthEmulator(auth, emulator);
    }
    return FirebaseAuthGateway(auth);
  } on Object catch (error) {
    // The code or type only: messages can contain addresses or configuration values. With
    // `emulator-config-failed` this browser kept a sign-in from before the emulator address was
    // kept: one reload connects it to the emulator.
    debugPrint(
      'Sign-in is unavailable: Firebase did not start '
      '(${error is FirebaseException ? error.code : error.runtimeType}).',
    );
    return const UnavailableAuthGateway();
  }
}

/// Points [auth] at the Auth emulator at [hostPort] (`CIMHANS_AUTH_EMULATOR_HOST`), exactly that
/// address. FlutterFire would replace `localhost` and `127.0.0.1` with `10.0.2.2` on Android: the
/// address at which only the Android emulator reaches the computer. A phone on USB reaches the
/// computer's Auth emulator at `127.0.0.1` through `adb reverse`, and with the replaced address
/// sign-in failed as "no connection". The Android emulator can use `adb reverse` too, or a
/// configuration that names `10.0.2.2` itself (`config/README.md`).
@visibleForTesting
Future<void> connectAuthEmulator(FirebaseAuth auth, String hostPort) async {
  final separator = hostPort.lastIndexOf(':');
  await auth.useAuthEmulator(
    hostPort.substring(0, separator),
    int.parse(hostPort.substring(separator + 1)),
    automaticHostMapping: false,
  );
  // The emulator accepts SMS codes without reCAPTCHA; nothing is loaded from Google.
  await auth.setSettings(appVerificationDisabledForTesting: true);
}

/// [AuthGateway] on Firebase Authentication. The Firebase SDK keeps the tokens (Keychain or
/// Keystore on mobile, its own storage on web); the app never stores them itself.
final class FirebaseAuthGateway implements AuthGateway {
  FirebaseAuthGateway(this._auth);

  final FirebaseAuth _auth;

  @override
  bool get available => true;

  @override
  Stream<AuthAccount?> accountChanges() => _auth.userChanges().map(_accountOf);

  @override
  AuthAccount? get currentAccount => _accountOf(_auth.currentUser);

  static AuthAccount? _accountOf(User? user) => user == null
      ? null
      : AuthAccount(
          uid: user.uid,
          email: user.email,
          emailVerified: user.emailVerified,
        );

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(() async {
        try {
          await _auth.signInWithEmailAndPassword(
            email: email,
            password: password,
          );
        } on FirebaseAuthMultiFactorException catch (error) {
          throw SecondFactorRequired(_Challenge(error.resolver));
        }
      });

  @override
  Future<SmsVerification> sendSignInCode(SecondFactorChallenge challenge) =>
      _guard(() {
        final resolver = (challenge as _Challenge).resolver;
        final phone = resolver.hints
            .whereType<PhoneMultiFactorInfo>()
            .firstOrNull;
        if (phone == null) {
          throw const AuthFailure(AuthFailureReason.unavailable);
        }
        return _sendCode(
          (callbacks) => _auth.verifyPhoneNumber(
            multiFactorSession: resolver.session,
            multiFactorInfo: phone,
            verificationCompleted: callbacks.completed,
            verificationFailed: callbacks.failed,
            codeSent: callbacks.codeSent,
            codeAutoRetrievalTimeout: callbacks.timeout,
          ),
        );
      });

  @override
  Future<void> completeSignIn(
    SecondFactorChallenge challenge,
    SmsVerification verification,
    String code,
  ) => _guard(() async {
    final resolver = (challenge as _Challenge).resolver;
    await resolver.resolveSignIn(
      PhoneMultiFactorGenerator.getAssertion(_credential(verification, code)),
    );
  });

  @override
  Future<void> createAccount({
    required String email,
    required String password,
  }) => _guard(
    () =>
        _auth.createUserWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<void> sendEmailVerification() =>
      _guard(() => _signedInUser().sendEmailVerification());

  @override
  Future<AuthAccount?> reload() => _guard(() async {
    final user = _auth.currentUser;
    if (user == null) {
      return null;
    }
    // The API reads email_verified from the token: get a new one first, so that when reload()
    // announces the verified address, the next request already carries it.
    await user.getIdToken(true);
    await user.reload();
    return _accountOf(_auth.currentUser);
  });

  @override
  Future<void> sendPasswordReset(String email) => _guard(() async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      // Answer the same whether or not the address has a sign-in.
      if (error.code != 'user-not-found') {
        rethrow;
      }
    }
  });

  @override
  Future<SmsVerification> sendEnrolmentCode(String phoneNumber) =>
      _guard(() async {
        final session = await _signedInUser().multiFactor.getSession();
        return _sendCode(
          (callbacks) => _auth.verifyPhoneNumber(
            multiFactorSession: session,
            phoneNumber: phoneNumber,
            verificationCompleted: callbacks.completed,
            verificationFailed: callbacks.failed,
            codeSent: callbacks.codeSent,
            codeAutoRetrievalTimeout: callbacks.timeout,
          ),
        );
      });

  /// The name the identity provider stores with the second factor. Not shown in the app (it
  /// shows the masked number); without a name the web SDK sends `"displayName": null`, which the
  /// Identity Toolkit API refuses as invalid JSON.
  static const String _phoneFactorName = 'Text message';

  @override
  Future<void> enrolPhone(SmsVerification verification, String code) => _guard(
    () async {
      final user = _signedInUser();
      await user.multiFactor.enroll(
        PhoneMultiFactorGenerator.getAssertion(_credential(verification, code)),
        displayName: _phoneFactorName,
      );
      // The new token states that this sign-in used the second factor.
      await user.getIdToken(true);
    },
  );

  @override
  Future<List<EnrolledSecondFactor>> secondFactors() => _guard(() async {
    final factors = await _signedInUser().multiFactor.getEnrolledFactors();
    return <EnrolledSecondFactor>[
      for (final factor in factors.whereType<PhoneMultiFactorInfo>())
        EnrolledSecondFactor(phoneNumber: factor.phoneNumber),
    ];
  });

  @override
  Future<void> removeSecondFactors() => _guard(() async {
    final user = _signedInUser();
    for (final factor in await user.multiFactor.getEnrolledFactors()) {
      // Firebase may end the sign-in when a factor is removed; then nothing more can be done.
      if (_auth.currentUser == null) {
        break;
      }
      await user.multiFactor.unenroll(multiFactorInfo: factor);
    }
  });

  @override
  Future<String?> idToken() =>
      _guard(() async => _auth.currentUser?.getIdToken());

  @override
  Future<void> signOut() => _guard(_auth.signOut);

  User _signedInUser() {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthFailure(AuthFailureReason.signInAgain);
    }
    return user;
  }

  static PhoneAuthCredential _credential(
    SmsVerification verification,
    String code,
  ) => PhoneAuthProvider.credential(
    verificationId: (verification as _SentCode).verificationId,
    smsCode: code,
  );

  /// Starts a phone verification and completes when the SMS was sent (or sending failed).
  static Future<SmsVerification> _sendCode(
    Future<void> Function(_PhoneCallbacks callbacks) start,
  ) async {
    final sent = Completer<SmsVerification>();
    final callbacks = _PhoneCallbacks(
      completed: (_) {},
      failed: (error) {
        if (!sent.isCompleted) {
          sent.completeError(error);
        }
      },
      codeSent: (verificationId, _) {
        if (!sent.isCompleted) {
          sent.complete(_SentCode(verificationId));
        }
      },
      timeout: (_) {},
    );
    await start(callbacks);
    return sent.future;
  }

  /// Runs [action] and turns Firebase errors into [AuthFailure]s.
  static Future<T> _guard<T>(FutureOr<T> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthMultiFactorException {
      rethrow;
    } on FirebaseAuthException catch (error) {
      throw AuthFailure(reasonFor(error.code));
    } on FirebaseException {
      throw const AuthFailure(AuthFailureReason.unavailable);
    }
  }

  /// Firebase error codes in the app's terms. Exposed for tests.
  @visibleForTesting
  static AuthFailureReason reasonFor(String code) => switch (code) {
    'invalid-credential' ||
    'invalid-login-credentials' ||
    'wrong-password' ||
    'user-not-found' => AuthFailureReason.invalidCredentials,
    'email-already-in-use' => AuthFailureReason.emailInUse,
    'weak-password' ||
    'password-does-not-meet-requirements' => AuthFailureReason.weakPassword,
    'invalid-email' || 'missing-email' => AuthFailureReason.invalidEmail,
    'invalid-verification-code' ||
    'invalid-verification-id' ||
    'missing-verification-code' ||
    'code-expired' ||
    'session-expired' => AuthFailureReason.invalidCode,
    'invalid-phone-number' ||
    'missing-phone-number' => AuthFailureReason.invalidPhoneNumber,
    'too-many-requests' ||
    'quota-exceeded' => AuthFailureReason.tooManyRequests,
    'network-request-failed' => AuthFailureReason.network,
    'user-disabled' => AuthFailureReason.accountDisabled,
    'requires-recent-login' ||
    'user-token-expired' ||
    'user-mismatch' => AuthFailureReason.signInAgain,
    _ => AuthFailureReason.unavailable,
  };
}

final class _Challenge implements SecondFactorChallenge {
  _Challenge(this.resolver);

  final MultiFactorResolver resolver;

  @override
  String? get phoneHint =>
      resolver.hints.whereType<PhoneMultiFactorInfo>().firstOrNull?.phoneNumber;
}

final class _SentCode implements SmsVerification {
  _SentCode(this.verificationId);

  final String verificationId;
}

final class _PhoneCallbacks {
  _PhoneCallbacks({
    required this.completed,
    required this.failed,
    required this.codeSent,
    required this.timeout,
  });

  final PhoneVerificationCompleted completed;
  final PhoneVerificationFailed failed;
  final PhoneCodeSent codeSent;
  final PhoneCodeAutoRetrievalTimeout timeout;
}
