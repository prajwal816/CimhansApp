import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Layout of the screens before the shell: the logo bar, an optional back button, a heading and
/// one column of at most 480 dp.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.children,
    this.onBack,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: CimhansAppBar(
        leading: onBack == null
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: l10n.actionBack,
                onPressed: onBack,
              ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: CimhansSpacing.pagePadding(context),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(height: CimhansSpacing.md),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Space between the parts of a form.
const Widget formGap = SizedBox(height: CimhansSpacing.md);

/// Space between a form's buttons.
const Widget buttonGap = SizedBox(height: CimhansSpacing.xs);

/// A filled button that shows progress and ignores taps while its action runs.
class BusyFilledButton extends StatelessWidget {
  const BusyFilledButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox.square(
                dimension: CimhansSizes.inlineIcon,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: AppLocalizations.of(context).busyLabel,
                ),
              ),
              const SizedBox(width: CimhansSpacing.xs),
              Flexible(child: Text(label)),
            ],
          )
        : Text(label),
  );
}

/// A form's error or confirmation, announced to screen readers when it appears.
class FormNotice extends StatelessWidget {
  const FormNotice.error(this.message, {super.key}) : tone = StatusTone.error;

  const FormNotice.info(this.message, {super.key}) : tone = StatusTone.info;

  const FormNotice.success(this.message, {super.key})
    : tone = StatusTone.success;

  final String message;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: CimhansSpacing.md),
    child: NoticeBanner(message: message, tone: tone, liveRegion: true),
  );
}

String authFailureMessage(
  AppLocalizations l10n,
  AuthFailureReason reason,
) => switch (reason) {
  AuthFailureReason.invalidCredentials => l10n.authFailureInvalidCredentials,
  AuthFailureReason.emailInUse => l10n.authFailureEmailInUse,
  AuthFailureReason.weakPassword => l10n.authFailureWeakPassword,
  AuthFailureReason.invalidEmail => l10n.authFailureInvalidEmail,
  AuthFailureReason.invalidCode => l10n.authFailureInvalidCode,
  AuthFailureReason.invalidPhoneNumber => l10n.authFailureInvalidPhoneNumber,
  AuthFailureReason.tooManyRequests => l10n.authFailureTooManyRequests,
  AuthFailureReason.network => l10n.authFailureNetwork,
  AuthFailureReason.accountDisabled => l10n.authFailureAccountDisabled,
  AuthFailureReason.signInAgain => l10n.authFailureSignInAgain,
  AuthFailureReason.unavailable => l10n.authFailureUnavailable,
};

/// What to tell the person about an API failure that the screen has no own message for.
String problemMessage(AppLocalizations l10n, ApiProblem problem) =>
    switch (problem.code) {
      ApiProblem.networkCode => l10n.problemNetwork,
      'rate_limited' => l10n.problemRateLimited,
      'internal_error' ||
      'service_unavailable' ||
      'retry' ||
      ApiProblem.unexpectedResponseCode => l10n.problemUnavailable,
      _ => problem.title ?? l10n.problemGeneric,
    };

final RegExp _emailAddress = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final RegExp _e164 = RegExp(r'^\+[1-9][0-9]{7,14}$');
final RegExp _smsCode = RegExp(r'^[0-9]{6}$');

/// The shortest password the app accepts for a new sign-in. The identity provider's password
/// policy (decision D3) decides finally.
const int minimumPasswordLength = 8;

bool isEmailAddress(String value) => _emailAddress.hasMatch(value);

/// A mobile number as typed, without the spaces, dashes and brackets people add for reading.
String normalisePhoneNumber(String value) =>
    value.replaceAll(RegExp(r'[\s()-]'), '');

/// The API's rule (`E164_PHONE` in the backend): `+`, country code and number, 8–15 digits.
bool isE164PhoneNumber(String value) => _e164.hasMatch(value);

bool isSmsCode(String value) => _smsCode.hasMatch(value);

/// The documents an account requires (privacy notice, terms of use), each with its full text,
/// and the box that accepts them all. Placeholder texts carry the "NOT LEGAL TEXT" marker.
class ConsentDocumentsView extends StatelessWidget {
  const ConsentDocumentsView({
    super.key,
    required this.documents,
    required this.accepted,
    required this.onAcceptedChanged,
    this.showMissingAcceptance = false,
    this.showHeading = true,
  });

  final List<api.ConsentDocumentDto> documents;
  final bool accepted;
  final ValueChanged<bool> onAcceptedChanged;

  /// Shows that the box must be ticked (after a submit without it).
  final bool showMissingAcceptance;
  final bool showHeading;

  static String versionLabel(num version) =>
      version == version.truncate() ? '${version.toInt()}' : '$version';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showHeading)
          Semantics(
            header: true,
            child: Text(l10n.documentsHeading, style: textTheme.titleLarge),
          ),
        for (final document in documents) ...<Widget>[
          const SizedBox(height: CimhansSpacing.sm),
          CimhansCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Semantics(
                  header: true,
                  child: Text(document.title, style: textTheme.titleMedium),
                ),
                Text(
                  l10n.documentsVersion(
                    version: versionLabel(document.version),
                  ),
                  style: textTheme.labelMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                if (document.isPlaceholder) ...<Widget>[
                  const SizedBox(height: CimhansSpacing.sm),
                  NoticeBanner(
                    title: l10n.documentsPlaceholderTitle,
                    message: l10n.documentsPlaceholderBody,
                    tone: StatusTone.warning,
                  ),
                ],
                const SizedBox(height: CimhansSpacing.sm),
                Text(document.body, style: textTheme.bodyMedium),
              ],
            ),
          ),
        ],
        const SizedBox(height: CimhansSpacing.sm),
        CheckboxListTile(
          value: accepted,
          onChanged: (value) => onAcceptedChanged(value ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.documentsAccept),
        ),
        if (showMissingAcceptance && !accepted)
          FormNotice.error(l10n.validationAcceptDocuments),
      ],
    );
  }
}
