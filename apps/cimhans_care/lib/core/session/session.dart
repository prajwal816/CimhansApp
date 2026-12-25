import 'dart:async';

import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/api/api_providers.dart';
import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The three account types. The values match `users.account_type` in the database, where an
/// account's type is fixed when it is created and can never change.
enum AccountType { parent, therapist, admin }

/// Who is using the app, and what has to happen before they reach their shell.
///
/// The steps after signing in, in order: verify the email address, create the account (parent
/// registration or staff invitation), set up the second factor (staff), accept new documents.
/// The server enforces each of them on every request; these states only show the right screen.
@immutable
sealed class Session {
  const Session();
}

/// Finding out who is signed in: the identity provider restores the sign-in, then `GET /me`
/// says which account it belongs to.
final class SessionLoading extends Session {
  const SessionLoading();
}

/// Nobody is signed in.
final class SignedOut extends Session {
  const SignedOut({this.ended = false, this.idleMinutes});

  /// The sign-in ended without the person signing out on this device, for example after
  /// "sign out of all devices" elsewhere.
  final bool ended;

  /// Set when a staff web session was signed out after this many minutes without activity
  /// (AUTH-11); [ended] is then true as well.
  final int? idleMinutes;
}

/// Signed in with an email address that is not verified yet (AUTH-02).
final class EmailNotVerified extends Session {
  const EmailNotVerified({this.email});

  final String? email;
}

/// A verified sign-in that has no CIMHANS Care account yet: register as a parent, or accept a
/// staff invitation.
final class RegistrationRequired extends Session {
  const RegistrationRequired({this.email});

  final String? email;
}

/// A staff account signed in without a second factor: it sets one up before anything else
/// (AUTH-04; the API answers `403 mfa_required` meanwhile).
final class SecondFactorSetupRequired extends Session {
  const SecondFactorSetupRequired({this.email});

  final String? email;
}

/// Documents to accept before anything else (AUTH-14).
final class ConsentRequired extends Session {
  const ConsentRequired({
    required this.pendingDocumentIds,
    required this.language,
  });

  final Set<String> pendingDocumentIds;

  /// The account's language: the documents to accept are the ones in this language.
  final api.Language language;
}

/// `GET /me` failed for another reason, for example no connection or an inactive account.
final class SessionFailed extends Session {
  const SessionFailed(this.problem);

  final ApiProblem problem;
}

/// A signed-in user with an account. The account type and permissions come from the server
/// (`GET /me`); the app never chooses or changes them.
final class SignedIn extends Session {
  const SignedIn({
    required this.accountType,
    this.permissions = const <String>{},
    this.fullName = '',
    this.email = '',
    this.idleLockMinutes,
  });

  final AccountType accountType;

  /// Permission keys from the server, used only to hide what the user cannot use: the server
  /// enforces every permission itself.
  final Set<String> permissions;

  final String fullName;
  final String email;

  /// Staff web sessions sign out after this many minutes without activity (AUTH-11; the
  /// setting `security.staff_idle_lock_minutes`). Null for parents.
  final int? idleLockMinutes;

  bool can(String permission) => permissions.contains(permission);
}

/// Problem codes that mean the session itself changed on the server: the sign-in ended or was
/// revoked, the account was deactivated, or a step (second factor, new documents) is now due.
/// A screen whose API call fails with one of them asks for the session again
/// ([SessionController.recheckAfter]); the router then opens the screen for the new state.
///
/// Not `employee_inactive`: that is a conflict about another employee (inviting, assigning or
/// approving someone who no longer works at the clinic, M04), which the screen explains. An
/// inactive account of one's own is `account_inactive`.
const Set<String> sessionProblemCodes = <String>{
  'authentication_required',
  'account_inactive',
  'registration_required',
  'mfa_required',
  'consent_required',
};

/// The session state for an account as `GET /me` (and the account-creating calls) report it.
Session sessionFor(api.MeDto me) {
  if (me.mfaRequired && !me.mfaSatisfied) {
    return SecondFactorSetupRequired(email: me.email);
  }
  if (me.pendingConsents.isNotEmpty) {
    return ConsentRequired(
      pendingDocumentIds: <String>{
        for (final document in me.pendingConsents) document.id,
      },
      language: me.preferredLanguage,
    );
  }
  return SignedIn(
    accountType: switch (me.accountType) {
      api.AccountType.parent => AccountType.parent,
      api.AccountType.therapist => AccountType.therapist,
      api.AccountType.admin => AccountType.admin,
    },
    permissions: <String>{
      for (final permission in me.permissions) permission.value,
    },
    fullName: me.fullName,
    email: me.email,
    idleLockMinutes: me.idleLockMinutes,
  );
}

/// Holds the session: follows the identity provider's sign-in and asks the API which account it
/// belongs to.
///
/// There is deliberately no method that sets or switches the account type: the only way to
/// another shell is another account.
class SessionController extends Notifier<Session> {
  StreamSubscription<AuthAccount?>? _accounts;
  AuthAccount? _account;
  bool _seenFirstAccount = false;

  /// Counts lookups, so that an answer for an earlier sign-in is ignored.
  int _lookup = 0;

  /// Set when the API refused the sign-in itself, so the next [SignedOut] says it ended.
  bool _signInEnded = false;

  AuthGateway get _auth => ref.read(authGatewayProvider);

  @override
  Session build() {
    final auth = ref.watch(authGatewayProvider);
    _accounts = auth.accountChanges().listen(_onAccount);
    ref.onDispose(() => _accounts?.cancel());
    return auth.available ? const SessionLoading() : const SignedOut();
  }

  void _onAccount(AuthAccount? account) {
    // The provider reports every token refresh too; only a different account or a newly
    // verified email address needs a new lookup.
    if (_seenFirstAccount && account == _account) {
      return;
    }
    _seenFirstAccount = true;
    _account = account;
    unawaited(_resolve());
  }

  /// Looks the account up again: after setting up the second factor, or for "Try again".
  Future<void> refresh() {
    _account = _auth.currentAccount;
    return _resolve();
  }

  /// For a screen whose API call failed with [problem]. When the problem means the session
  /// changed ([sessionProblemCodes]), looks the account up again and returns true: the router
  /// then leaves the screen (for example to sign-in, saying the sign-in ended). Returns false
  /// for every other problem, which the screen shows itself.
  Future<bool> recheckAfter(ApiProblem problem) async {
    if (!sessionProblemCodes.contains(problem.code)) {
      return false;
    }
    await refresh();
    return true;
  }

  /// Takes the account as an account-creating call (registration, invitation, documents)
  /// returned it.
  void accept(api.MeDto me) {
    _lookup++;
    state = sessionFor(me);
  }

  Future<void> signOut() => _signOutTo(const SignedOut());

  /// The idle lock (AUTH-11): signs out after [minutes] without activity, and the sign-in
  /// screen says why.
  Future<void> signOutAfterIdle(int minutes) =>
      _signOutTo(SignedOut(ended: true, idleMinutes: minutes));

  Future<void> _signOutTo(SignedOut signedOut) async {
    ref.read(pendingInvitationProvider.notifier).clear();
    try {
      await _auth.signOut();
    } on AuthFailure {
      // Signing out only clears the device; the session ends here regardless.
    }
    _lookup++;
    _account = null;
    state = signedOut;
  }

  /// "Sign out of all devices" (AUTH-07): the API rejects every earlier sign-in, then this
  /// device signs out too. Throws [ApiProblem] when the API could not be reached; nothing has
  /// changed then.
  Future<void> signOutEverywhere() async {
    await callApi(() => ref.read(cimhansApiProvider).me.meSignOutEverywhere());
    await signOut();
  }

  Future<void> _resolve() async {
    final lookup = ++_lookup;
    final account = _account;
    if (account == null) {
      state = SignedOut(ended: _signInEnded);
      _signInEnded = false;
      return;
    }
    if (!account.emailVerified) {
      state = EmailNotVerified(email: account.email);
      return;
    }
    state = const SessionLoading();
    try {
      final me = await callApi(() => ref.read(cimhansApiProvider).me.meGet());
      if (lookup == _lookup) {
        state = sessionFor(me);
      }
    } on ApiProblem catch (problem) {
      if (lookup != _lookup) {
        return;
      }
      switch (problem.code) {
        case 'registration_required':
          state = RegistrationRequired(email: account.email);
        case 'email_not_verified':
          state = EmailNotVerified(email: account.email);
        case 'authentication_required':
          // Signed out everywhere, or the token is no longer accepted: start again.
          await _endSignIn();
        default:
          state = SessionFailed(problem);
      }
    }
  }

  Future<void> _endSignIn() async {
    ref.read(pendingInvitationProvider.notifier).clear();
    _signInEnded = true;
    try {
      await _auth.signOut();
    } on AuthFailure {
      // Fall through: the state below ends the session on this device anyway.
    }
    if (_account != null) {
      _lookup++;
      _account = null;
      _signInEnded = false;
      state = const SignedOut(ended: true);
    }
  }
}

final sessionProvider = NotifierProvider<SessionController, Session>(
  SessionController.new,
);

/// The token of a staff invitation link, kept in memory only until the invitation is accepted
/// or the person signs out. It is lost when the page reloads; the link still works then.
class PendingInvitation extends Notifier<String?> {
  @override
  String? build() => null;

  void remember(String token) => state = token;

  void clear() => state = null;
}

final pendingInvitationProvider = NotifierProvider<PendingInvitation, String?>(
  PendingInvitation.new,
);
