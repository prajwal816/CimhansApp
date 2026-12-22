import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The three account types. The values match `users.account_type` in the database, where an
/// account's type is fixed when it is created and can never change.
enum AccountType { parent, therapist, admin }

/// Who is using the app.
@immutable
sealed class Session {
  const Session();
}

/// Nobody is signed in.
final class SignedOut extends Session {
  const SignedOut();
}

/// A signed-in user. The account type and permissions come from the server (`GET /me`, from
/// milestone M02); the app never chooses or changes them.
final class SignedIn extends Session {
  const SignedIn({
    required this.accountType,
    this.permissions = const <String>{},
  });

  final AccountType accountType;

  /// Permission keys from the server, used only to hide what the user cannot use: the server
  /// enforces every permission itself.
  final Set<String> permissions;

  bool can(String permission) => permissions.contains(permission);
}

/// Holds the session.
///
/// Until sign-in exists (M02) the session is always [SignedOut]. There is deliberately no method
/// that sets or switches the account type: the only way to another shell is another account.
class SessionController extends Notifier<Session> {
  @override
  Session build() => const SignedOut();
}

final sessionProvider = NotifierProvider<SessionController, Session>(
  SessionController.new,
);
