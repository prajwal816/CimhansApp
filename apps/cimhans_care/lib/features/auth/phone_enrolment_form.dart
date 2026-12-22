import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Enrols a mobile number as the second factor (AUTH-04): the number, then the code sent to it
/// by text message. Staff use it before their first use, parents in Settings if they want to.
/// The number is stored by the identity provider; the app does not keep it.
class PhoneEnrolmentForm extends ConsumerStatefulWidget {
  const PhoneEnrolmentForm({super.key, required this.onEnrolled});

  /// Runs once the number is enrolled. An [AuthFailure] it throws is shown in the form.
  final Future<void> Function() onEnrolled;

  @override
  ConsumerState<PhoneEnrolmentForm> createState() => _PhoneEnrolmentFormState();
}

class _PhoneEnrolmentFormState extends ConsumerState<PhoneEnrolmentForm> {
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _code = TextEditingController();
  bool _busy = false;
  String? _phoneError;
  String? _codeError;
  String? _failure;
  String? _sentTo;
  SmsVerification? _verification;

  @override
  void dispose() {
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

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

  Future<void> _sendCode() async {
    final phone = normalisePhoneNumber(_phone.text);
    setState(
      () => _phoneError = isE164PhoneNumber(phone)
          ? null
          : AppLocalizations.of(context).validationMobileNumber,
    );
    if (_phoneError != null) {
      return;
    }
    await _run(() async {
      final verification = await ref
          .read(authGatewayProvider)
          .sendEnrolmentCode(phone);
      if (mounted) {
        setState(() {
          _verification = verification;
          _sentTo = phone;
        });
      }
    });
  }

  Future<void> _confirm() async {
    final verification = _verification;
    final code = _code.text.trim();
    setState(
      () => _codeError = isSmsCode(code)
          ? null
          : AppLocalizations.of(context).validationCode,
    );
    if (_codeError != null || verification == null) {
      return;
    }
    await _run(() async {
      await ref.read(authGatewayProvider).enrolPhone(verification, code);
      await widget.onEnrolled();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final sentTo = _sentTo;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_failure != null) FormNotice.error(_failure!),
        if (sentTo == null) ...<Widget>[
          LabeledTextField(
            label: l10n.mobileNumberLabel,
            controller: _phone,
            helperText: l10n.mobileNumberHelper,
            errorText: _phoneError,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[AutofillHints.telephoneNumber],
            onSubmitted: (_) => _sendCode(),
          ),
          formGap,
          BusyFilledButton(
            label: l10n.secondFactorSendCode,
            busy: _busy,
            onPressed: _sendCode,
          ),
        ] else ...<Widget>[
          Text(
            l10n.secondFactorCodeSentTo(phone: sentTo),
            style: textTheme.bodyLarge,
          ),
          formGap,
          LabeledTextField(
            label: l10n.codeLabel,
            controller: _code,
            errorText: _codeError,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[AutofillHints.oneTimeCode],
            onSubmitted: (_) => _confirm(),
          ),
          formGap,
          BusyFilledButton(
            label: l10n.secondFactorConfirm,
            busy: _busy,
            onPressed: _confirm,
          ),
          buttonGap,
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _sentTo = null;
                    _verification = null;
                    _code.clear();
                  }),
            child: Text(l10n.secondFactorOtherNumber),
          ),
        ],
      ],
    );
  }
}
