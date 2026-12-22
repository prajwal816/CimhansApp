import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// First step of a parent's registration, and of an invited staff member's: create the sign-in
/// (email address and password) and send the verification link. The account itself is created
/// after the address is verified (`/register` or `/invitation`).
class SignUpPage extends ConsumerStatefulWidget {
  const SignUpPage({super.key});

  @override
  ConsumerState<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends ConsumerState<SignUpPage> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;
  String? _emailError;
  String? _passwordError;
  String? _failure;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final email = _email.text.trim();
    setState(() {
      _emailError = isEmailAddress(email) ? null : l10n.validationEmail;
      _passwordError = _password.text.length < minimumPasswordLength
          ? l10n.validationPasswordLength
          : null;
      _failure = null;
    });
    if (_emailError != null || _passwordError != null) {
      return;
    }
    final auth = ref.read(authGatewayProvider);
    setState(() => _busy = true);
    try {
      await auth.createAccount(email: email, password: _password.text);
    } on AuthFailure catch (failure) {
      if (mounted) {
        setState(() {
          _busy = false;
          _failure = authFailureMessage(l10n, failure.reason);
        });
      }
      return;
    }
    // Signed in now: the session moves on to email verification. If sending fails, that screen
    // offers to send the link again.
    try {
      await auth.sendEmailVerification();
    } on AuthFailure {
      // See above.
    }
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final invitation = ref.watch(pendingInvitationProvider);
    return AuthScaffold(
      title: invitation == null ? l10n.signUpTitle : l10n.signUpInvitedTitle,
      onBack: () => context.go(
        invitation == null
            ? AppPaths.welcome
            : AppPaths.invitationWith(invitation),
      ),
      children: <Widget>[
        Text(
          invitation == null ? l10n.signUpBody : l10n.signUpInvitedBody,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        formGap,
        if (_failure != null) FormNotice.error(_failure!),
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              LabeledTextField(
                label: l10n.emailLabel,
                controller: _email,
                errorText: _emailError,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.email],
              ),
              formGap,
              LabeledTextField(
                label: l10n.passwordLabel,
                controller: _password,
                helperText: l10n.signUpPasswordHelper,
                errorText: _passwordError,
                obscureText: !_showPassword,
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.newPassword],
                onSubmitted: (_) => _create(),
              ),
            ],
          ),
        ),
        CheckboxListTile(
          value: _showPassword,
          onChanged: (value) => setState(() => _showPassword = value ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.showPassword),
        ),
        formGap,
        BusyFilledButton(
          label: l10n.signUpSubmit,
          busy: _busy,
          onPressed: _create,
        ),
        buttonGap,
        TextButton(
          onPressed: () => context.go(AppPaths.signIn),
          child: Text(l10n.signUpHaveSignIn),
        ),
      ],
    );
  }
}
