import 'dart:async';

import 'package:cimhans_care/core/auth/auth_gateway.dart';

/// An [AuthGateway] for tests: no Firebase, synthetic accounts only. SMS codes are always
/// [FakeAuthGateway.smsCode].
final class FakeAuthGateway implements AuthGateway {
  FakeAuthGateway({this._account, this.available = true});

  static const String smsCode = '123456';
  static const String token = 'synthetic-id-token';

  AuthAccount? _account;
  final StreamController<AuthAccount?> _changes =
      StreamController<AuthAccount?>.broadcast();

  @override
  final bool available;

  /// Names of the calls made, in order.
  final List<String> calls = <String>[];

  /// Makes the next call of that name fail with the value.
  final Map<String, Object> failNext = <String, Object>{};

  /// When set, [signIn] asks for a second factor sent to this (masked) number.
  String? secondFactorHint;

  /// The account's second factors: [enrolPhone] adds the number the code was sent to,
  /// [removeSecondFactors] removes them all.
  final List<EnrolledSecondFactor> enrolledFactors = <EnrolledSecondFactor>[];

  /// When true, [removeSecondFactors] also ends the sign-in, as Firebase may.
  bool signOutOnFactorRemoval = false;

  String? _enrolmentNumber;

  /// What [reload] reports for the email address.
  bool verifiedOnReload = false;

  /// The account [signIn] signs in.
  AuthAccount signInAccount = const AuthAccount(
    uid: 'synthetic-uid',
    email: 'sample.person@example.com',
    emailVerified: true,
  );

  Future<void> close() => _changes.close();

  /// Changes the account as Firebase would, for example when a sign-in expires.
  void emit(AuthAccount? account) {
    _account = account;
    _changes.add(account);
  }

  void _record(String name) {
    calls.add(name);
    final failure = failNext.remove(name);
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Stream<AuthAccount?> accountChanges() async* {
    yield _account;
    yield* _changes.stream;
  }

  @override
  AuthAccount? get currentAccount => _account;

  @override
  Future<void> signIn({required String email, required String password}) async {
    _record('signIn');
    if (secondFactorHint != null) {
      throw SecondFactorRequired(FakeChallenge(secondFactorHint));
    }
    emit(signInAccount);
  }

  @override
  Future<SmsVerification> sendSignInCode(
    SecondFactorChallenge challenge,
  ) async {
    _record('sendSignInCode');
    return const FakeSmsVerification();
  }

  @override
  Future<void> completeSignIn(
    SecondFactorChallenge challenge,
    SmsVerification verification,
    String code,
  ) async {
    _record('completeSignIn');
    if (code != smsCode) {
      throw const AuthFailure(AuthFailureReason.invalidCode);
    }
    emit(signInAccount);
  }

  @override
  Future<void> createAccount({
    required String email,
    required String password,
  }) async {
    _record('createAccount');
    emit(
      AuthAccount(uid: 'synthetic-new-uid', email: email, emailVerified: false),
    );
  }

  @override
  Future<void> sendEmailVerification() async =>
      _record('sendEmailVerification');

  @override
  Future<AuthAccount?> reload() async {
    _record('reload');
    final account = _account;
    if (account != null && verifiedOnReload && !account.emailVerified) {
      emit(
        AuthAccount(
          uid: account.uid,
          email: account.email,
          emailVerified: true,
        ),
      );
    }
    return _account;
  }

  @override
  Future<void> sendPasswordReset(String email) async =>
      _record('sendPasswordReset');

  @override
  Future<SmsVerification> sendEnrolmentCode(String phoneNumber) async {
    _record('sendEnrolmentCode');
    _enrolmentNumber = phoneNumber;
    return const FakeSmsVerification();
  }

  @override
  Future<void> enrolPhone(SmsVerification verification, String code) async {
    _record('enrolPhone');
    if (code != smsCode) {
      throw const AuthFailure(AuthFailureReason.invalidCode);
    }
    enrolledFactors.add(
      EnrolledSecondFactor(phoneNumber: _enrolmentNumber ?? ''),
    );
  }

  @override
  Future<List<EnrolledSecondFactor>> secondFactors() async {
    _record('secondFactors');
    return List<EnrolledSecondFactor>.of(enrolledFactors);
  }

  @override
  Future<void> removeSecondFactors() async {
    _record('removeSecondFactors');
    enrolledFactors.clear();
    if (signOutOnFactorRemoval) {
      emit(null);
    }
  }

  @override
  Future<String?> idToken() async {
    _record('idToken');
    return _account == null ? null : token;
  }

  @override
  Future<void> signOut() async {
    _record('signOut');
    emit(null);
  }
}

final class FakeChallenge implements SecondFactorChallenge {
  const FakeChallenge(this.phoneHint);

  @override
  final String? phoneHint;
}

final class FakeSmsVerification implements SmsVerification {
  const FakeSmsVerification();
}
