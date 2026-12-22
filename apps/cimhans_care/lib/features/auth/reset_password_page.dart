import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Password reset through the identity provider (AUTH-08). The answer is the same whether or not
/// the address has a sign-in, so nobody can find out who has an account.
class ResetPasswordPage extends ConsumerStatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> {
  final TextEditingController _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _emailError;
  String? _failure;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final email = _email.text.trim();
    setState(() {
      _emailError = isEmailAddress(email) ? null : l10n.validationEmail;
      _failure = null;
      _sent = false;
    });
    if (_emailError != null) {
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(authGatewayProvider).sendPasswordReset(email);
      _sent = true;
    } on AuthFailure catch (failure) {
      switch (failure.reason) {
        case AuthFailureReason.network || AuthFailureReason.tooManyRequests:
          _failure = authFailureMessage(l10n, failure.reason);
        case AuthFailureReason.invalidEmail:
          _emailError = l10n.validationEmail;
        default:
          // Anything else would tell whether the address has a sign-in.
          _sent = true;
      }
    }
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AuthScaffold(
      title: l10n.resetPasswordTitle,
      onBack: () => context.go(AppPaths.signIn),
      children: <Widget>[
        Text(
          l10n.resetPasswordBody,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        formGap,
        if (_sent) FormNotice.success(l10n.resetPasswordSent),
        if (_failure != null) FormNotice.error(_failure!),
        LabeledTextField(
          label: l10n.emailLabel,
          controller: _email,
          errorText: _emailError,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const <String>[AutofillHints.email],
          onSubmitted: (_) => _send(),
        ),
        formGap,
        BusyFilledButton(
          label: l10n.resetPasswordSubmit,
          busy: _busy,
          onPressed: _send,
        ),
        buttonGap,
        TextButton(
          onPressed: () => context.go(AppPaths.signIn),
          child: Text(l10n.resetPasswordBackToSignIn),
        ),
      ],
    );
  }
}
