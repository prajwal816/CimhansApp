import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The email address must be verified before an account is created (AUTH-02). The link opens
/// outside the app; "I've opened the link" reads the sign-in again, and the session moves on
/// once the address is verified.
class VerifyEmailPage extends ConsumerStatefulWidget {
  const VerifyEmailPage({super.key});

  @override
  ConsumerState<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends ConsumerState<VerifyEmailPage> {
  bool _busy = false;
  String? _notice;
  String? _failure;

  Future<void> _run(Future<String?> Function() action) async {
    setState(() {
      _busy = true;
      _notice = null;
      _failure = null;
    });
    try {
      final notice = await action();
      if (mounted) {
        setState(() => _notice = notice);
      }
    } on AuthFailure catch (failure) {
      if (mounted) {
        setState(
          () => _failure = authFailureMessage(
            AppLocalizations.of(context),
            failure.reason,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<String?> _check() async {
    final l10n = AppLocalizations.of(context);
    final account = await ref.read(authGatewayProvider).reload();
    return account?.emailVerified ?? false ? null : l10n.verifyEmailNotYet;
  }

  Future<String?> _resend() async {
    final l10n = AppLocalizations.of(context);
    await ref.read(authGatewayProvider).sendEmailVerification();
    return l10n.verifyEmailResent;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(sessionProvider);
    final email = session is EmailNotVerified ? session.email : null;
    return AuthScaffold(
      title: l10n.verifyEmailTitle,
      children: <Widget>[
        Text(
          email == null
              ? l10n.verifyEmailSent
              : l10n.verifyEmailSentTo(email: email),
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        formGap,
        if (_notice != null) FormNotice.info(_notice!),
        if (_failure != null) FormNotice.error(_failure!),
        BusyFilledButton(
          label: l10n.verifyEmailContinue,
          busy: _busy,
          onPressed: () => _run(_check),
        ),
        buttonGap,
        OutlinedButton(
          onPressed: _busy ? null : () => _run(_resend),
          child: Text(l10n.verifyEmailResend),
        ),
        buttonGap,
        TextButton(
          onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          child: Text(l10n.actionSignOut),
        ),
      ],
    );
  }
}
