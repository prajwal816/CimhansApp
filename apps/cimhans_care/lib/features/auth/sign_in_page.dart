import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Sign in with email address and password; accounts with a second factor then enter the code
/// sent by text message. Where to go next is the session's decision (see `redirect.dart`).
class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _code = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;
  String? _emailError;
  String? _passwordError;
  String? _codeError;
  String? _failure;
  SecondFactorChallenge? _challenge;
  SmsVerification? _verification;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  AuthGateway get _auth => ref.read(authGatewayProvider);

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await action();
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

  Future<void> _signIn() async {
    final l10n = AppLocalizations.of(context);
    final email = _email.text.trim();
    setState(() {
      _emailError = isEmailAddress(email) ? null : l10n.validationEmail;
      _passwordError = _password.text.isEmpty
          ? l10n.validationPasswordRequired
          : null;
    });
    if (_emailError != null || _passwordError != null) {
      return;
    }
    await _run(() async {
      try {
        await _auth.signIn(email: email, password: _password.text);
      } on SecondFactorRequired catch (required) {
        if (mounted) {
          setState(() => _challenge = required.challenge);
        }
        await _sendCode(required.challenge);
      }
    });
  }

  Future<void> _sendCode(SecondFactorChallenge challenge) async {
    final verification = await _auth.sendSignInCode(challenge);
    if (mounted) {
      setState(() => _verification = verification);
    }
  }

  Future<void> _confirmCode() async {
    final challenge = _challenge;
    final verification = _verification;
    final code = _code.text.trim();
    setState(
      () => _codeError = isSmsCode(code)
          ? null
          : AppLocalizations.of(context).validationCode,
    );
    if (_codeError != null || challenge == null || verification == null) {
      return;
    }
    await _run(() => _auth.completeSignIn(challenge, verification, code));
  }

  void _back() {
    if (_challenge != null) {
      setState(() {
        _challenge = null;
        _verification = null;
        _code.clear();
        _failure = null;
      });
      return;
    }
    final invitation = ref.read(pendingInvitationProvider);
    context.go(
      invitation == null
          ? AppPaths.welcome
          : AppPaths.invitationWith(invitation),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(sessionProvider);
    final invited = ref.watch(pendingInvitationProvider) != null;
    final challenge = _challenge;
    return AuthScaffold(
      title: challenge == null ? l10n.signInTitle : l10n.signInCodeTitle,
      onBack: _back,
      children: challenge == null
          ? <Widget>[
              if (session case SignedOut(ended: true, :final idleMinutes))
                FormNotice.info(
                  idleMinutes == null
                      ? l10n.signInEnded
                      : l10n.signInIdleEnded(minutes: idleMinutes),
                ),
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
                      errorText: _passwordError,
                      obscureText: !_showPassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const <String>[AutofillHints.password],
                      onSubmitted: (_) => _signIn(),
                    ),
                  ],
                ),
              ),
              CheckboxListTile(
                value: _showPassword,
                onChanged: (value) =>
                    setState(() => _showPassword = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.showPassword),
              ),
              formGap,
              BusyFilledButton(
                label: l10n.signInSubmit,
                busy: _busy,
                onPressed: _signIn,
              ),
              const SizedBox(height: CimhansSpacing.xs),
              TextButton(
                onPressed: () => context.go(AppPaths.resetPassword),
                child: Text(l10n.signInForgotPassword),
              ),
              TextButton(
                onPressed: () => context.go(AppPaths.signUp),
                child: Text(
                  invited
                      ? l10n.invitationCreateSignIn
                      : l10n.signInCreateAccount,
                ),
              ),
            ]
          : <Widget>[
              Text(
                challenge.phoneHint == null
                    ? l10n.signInCodeSent
                    : l10n.signInCodeSentTo(phone: challenge.phoneHint!),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              formGap,
              if (_failure != null) FormNotice.error(_failure!),
              LabeledTextField(
                label: l10n.codeLabel,
                controller: _code,
                errorText: _codeError,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.oneTimeCode],
                onSubmitted: (_) => _confirmCode(),
              ),
              formGap,
              BusyFilledButton(
                label: l10n.signInCodeSubmit,
                busy: _busy,
                onPressed: _verification == null ? null : _confirmCode,
              ),
              const SizedBox(height: CimhansSpacing.xs),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => _run(() => _sendCode(challenge)),
                child: Text(l10n.signInCodeResend),
              ),
            ],
    );
  }
}
