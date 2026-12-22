import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The signed-in sign-in account (Firebase), as the app needs it. Who the person is for the
/// clinic, their account type and permissions, comes from the API (`GET /me`), never from here.
@immutable
final class AuthAccount {
  const AuthAccount({
    required this.uid,
    required this.email,
    required this.emailVerified,
  });

  final String uid;
  final String? email;
  final bool emailVerified;

  @override
  bool operator ==(Object other) =>
      other is AuthAccount &&
      other.uid == uid &&
      other.email == email &&
      other.emailVerified == emailVerified;

  @override
  int get hashCode => Object.hash(uid, email, emailVerified);
}

/// Why a sign-in step failed, in terms the screens can explain. Deliberately coarse: a wrong
/// email address and a wrong password are the same failure, so nobody can probe who has an
/// account.
enum AuthFailureReason {
  invalidCredentials,
  emailInUse,
  weakPassword,
  invalidEmail,
  invalidCode,
  invalidPhoneNumber,
  tooManyRequests,
  network,
  accountDisabled,
  signInAgain,
  unavailable,
}

final class AuthFailure implements Exception {
  const AuthFailure(this.reason);

  final AuthFailureReason reason;

  @override
  String toString() => 'AuthFailure(${reason.name})';
}

/// The password was right and the account has a second factor: an SMS code is needed next.
final class SecondFactorRequired implements Exception {
  const SecondFactorRequired(this.challenge);

  final SecondFactorChallenge challenge;

  @override
  String toString() => 'SecondFactorRequired';
}

/// A sign-in waiting for its second factor.
abstract interface class SecondFactorChallenge {
  /// The enrolled phone number as the provider shows it, already masked (e.g. `+*******0123`).
  String? get phoneHint;
}

/// An SMS code that was sent, to be entered next.
abstract interface class SmsVerification {}

/// A second factor of the signed-in account: a mobile number that gets the sign-in codes.
@immutable
final class EnrolledSecondFactor {
  const EnrolledSecondFactor({required this.phoneNumber});

  /// The number as the identity provider gives it, in full or masked. Show only [ending].
  final String phoneNumber;

  /// The number's last four digits, for "the number ending in …".
  String get ending {
    final digits = phoneNumber.replaceAll(RegExp('[^0-9]'), '');
    return digits.length <= 4 ? digits : digits.substring(digits.length - 4);
  }

  @override
  bool operator ==(Object other) =>
      other is EnrolledSecondFactor && other.phoneNumber == phoneNumber;

  @override
  int get hashCode => phoneNumber.hashCode;
}

/// Sign-in operations. Tokens stay inside the implementation (the Firebase SDK keeps them);
/// only [idToken] hands one out, for the API's Authorization header.
abstract interface class AuthGateway {
  /// False when this build has no sign-in configured (staging and prod until decision D3).
  bool get available;

  /// The current account, then every change: sign-in, sign-out, a verified email address.
  Stream<AuthAccount?> accountChanges();

  AuthAccount? get currentAccount;

  /// Throws [AuthFailure], or [SecondFactorRequired] for accounts with a second factor.
  Future<void> signIn({required String email, required String password});

  /// Sends the SMS code for [challenge].
  Future<SmsVerification> sendSignInCode(SecondFactorChallenge challenge);

  Future<void> completeSignIn(
    SecondFactorChallenge challenge,
    SmsVerification verification,
    String code,
  );

  /// Creates a sign-in and signs in with it.
  Future<void> createAccount({required String email, required String password});

  Future<void> sendEmailVerification();

  /// Reads the account again (for example after the verification link was opened) and gets a
  /// fresh token, which then carries the new state.
  Future<AuthAccount?> reload();

  /// Sends a reset link if the address has a sign-in; says nothing about whether it has.
  Future<void> sendPasswordReset(String email);

  /// Sends an SMS code to [phoneNumber] (E.164) to enrol it as the second factor.
  Future<SmsVerification> sendEnrolmentCode(String phoneNumber);

  Future<void> enrolPhone(SmsVerification verification, String code);

  /// The signed-in account's second factors, as the identity provider lists them.
  Future<List<EnrolledSecondFactor>> secondFactors();

  /// Removes the signed-in account's second factors (parents only; staff keep theirs). The
  /// identity provider may end the sign-in as it does so, and refuses with
  /// [AuthFailureReason.signInAgain] when the sign-in is too old.
  Future<void> removeSecondFactors();

  /// The current ID token, refreshed by the SDK when needed; null when signed out. Throws
  /// [AuthFailure] when no current token can be had (offline, or the sign-in was revoked).
  Future<String?> idToken();

  Future<void> signOut();
}

/// For builds without sign-in: nobody is ever signed in, and every attempt fails.
final class UnavailableAuthGateway implements AuthGateway {
  const UnavailableAuthGateway();

  static const AuthFailure _failure = AuthFailure(
    AuthFailureReason.unavailable,
  );

  @override
  bool get available => false;

  @override
  Stream<AuthAccount?> accountChanges() => Stream<AuthAccount?>.value(null);

  @override
  AuthAccount? get currentAccount => null;

  @override
  Future<void> signIn({required String email, required String password}) =>
      Future<void>.error(_failure);

  @override
  Future<SmsVerification> sendSignInCode(SecondFactorChallenge challenge) =>
      Future<SmsVerification>.error(_failure);

  @override
  Future<void> completeSignIn(
    SecondFactorChallenge challenge,
    SmsVerification verification,
    String code,
  ) => Future<void>.error(_failure);

  @override
  Future<void> createAccount({
    required String email,
    required String password,
  }) => Future<void>.error(_failure);

  @override
  Future<void> sendEmailVerification() => Future<void>.error(_failure);

  @override
  Future<AuthAccount?> reload() => Future<AuthAccount?>.value();

  @override
  Future<void> sendPasswordReset(String email) => Future<void>.error(_failure);

  @override
  Future<SmsVerification> sendEnrolmentCode(String phoneNumber) =>
      Future<SmsVerification>.error(_failure);

  @override
  Future<void> enrolPhone(SmsVerification verification, String code) =>
      Future<void>.error(_failure);

  @override
  Future<List<EnrolledSecondFactor>> secondFactors() =>
      Future<List<EnrolledSecondFactor>>.value(const <EnrolledSecondFactor>[]);

  @override
  Future<void> removeSecondFactors() => Future<void>.error(_failure);

  @override
  Future<String?> idToken() => Future<String?>.value();

  @override
  Future<void> signOut() => Future<void>.value();
}

/// The app's sign-in. Overridden in `main()` (Firebase, or unavailable) and in tests (a fake).
final authGatewayProvider = Provider<AuthGateway>(
  (ref) => const UnavailableAuthGateway(),
);
