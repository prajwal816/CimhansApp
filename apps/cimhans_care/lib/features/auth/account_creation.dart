import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/api/api_providers.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// `/register`: a verified sign-in without an account. With an invitation link opened in this
/// session it accepts the invitation; otherwise it registers a parent (AUTH-01, AUTH-03).
class RegistrationPage extends ConsumerWidget {
  const RegistrationPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invitation = ref.watch(pendingInvitationProvider);
    return invitation == null
        ? const ParentRegistrationForm()
        : InvitationAcceptance(token: invitation);
  }
}

/// The documents every account requires, loaded in English (the app's only language so far).
/// Shared by both ways of creating an account.
mixin _CurrentDocuments<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  static const api.Language language = api.Language.en;

  List<api.ConsentDocumentDto>? documents;
  ApiProblem? documentsProblem;
  bool accepted = false;
  bool showMissingAcceptance = false;

  @override
  void initState() {
    super.initState();
    _fetchDocuments();
  }

  /// Loads the documents again: "Try again", or after they changed.
  Future<void> loadDocuments() {
    setState(() {
      documents = null;
      documentsProblem = null;
      accepted = false;
    });
    return _fetchDocuments();
  }

  Future<void> _fetchDocuments() async {
    try {
      final list = await callApi(
        () => ref
            .read(cimhansApiProvider)
            .consents
            .consentDocumentsCurrent(language: language),
      );
      if (mounted) {
        setState(() => documents = list.items);
      }
    } on ApiProblem catch (problem) {
      if (mounted) {
        setState(() => documentsProblem = problem);
      }
    }
  }

  /// The documents, their loading state or the reason they are missing.
  Widget documentsSection(AppLocalizations l10n) {
    final problem = documentsProblem;
    if (problem != null) {
      return ErrorState(
        title: problemMessage(l10n, problem),
        requestId: problem.requestId,
        onRetry: loadDocuments,
      );
    }
    final current = documents;
    if (current == null) {
      return const LoadingSkeleton(lines: 6);
    }
    if (current.isEmpty) {
      return FormNotice.info(l10n.registerUnavailable);
    }
    return ConsentDocumentsView(
      documents: current,
      accepted: accepted,
      showMissingAcceptance: showMissingAcceptance,
      onAcceptedChanged: (value) => setState(() => accepted = value),
    );
  }

  /// The documents can be accepted only once they are shown and the box is ticked.
  List<String>? acceptedDocumentIds() {
    final current = documents;
    if (current == null || current.isEmpty) {
      return null;
    }
    if (!accepted) {
      setState(() => showMissingAcceptance = true);
      return null;
    }
    return <String>[for (final document in current) document.id];
  }
}

/// AUTH-01: full name, mobile number and the documents. The phone number is stored unverified;
/// it is confirmed by a code before the first booking (M05).
class ParentRegistrationForm extends ConsumerStatefulWidget {
  const ParentRegistrationForm({super.key});

  @override
  ConsumerState<ParentRegistrationForm> createState() =>
      _ParentRegistrationFormState();
}

class _ParentRegistrationFormState extends ConsumerState<ParentRegistrationForm>
    with _CurrentDocuments<ParentRegistrationForm> {
  final TextEditingController _fullName = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  bool _busy = false;
  String? _fullNameError;
  String? _phoneError;
  String? _failure;

  @override
  void dispose() {
    _fullName.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final fullName = _fullName.text.trim();
    final phone = normalisePhoneNumber(_phone.text);
    setState(() {
      _fullNameError = fullName.isEmpty || fullName.length > 120
          ? l10n.validationFullName
          : null;
      _phoneError = isE164PhoneNumber(phone)
          ? null
          : l10n.validationMobileNumber;
      _failure = null;
    });
    final documentIds = acceptedDocumentIds();
    if (_fullNameError != null || _phoneError != null || documentIds == null) {
      return;
    }
    setState(() => _busy = true);
    final session = ref.read(sessionProvider.notifier);
    try {
      final me = await callApi(
        () => ref
            .read(cimhansApiProvider)
            .auth
            .authRegisterParent(
              body: api.RegisterParentDto(
                fullName: fullName,
                phoneE164: phone,
                preferredLanguage: _CurrentDocuments.language,
                acceptedConsentDocumentIds: documentIds,
              ),
            ),
      );
      session.accept(me);
    } on ApiProblem catch (problem) {
      if (!mounted) {
        return;
      }
      switch (problem.code) {
        case 'consents_outdated':
          setState(() => _failure = l10n.documentsChanged);
          await loadDocuments();
        case 'registration_unavailable':
          setState(() => _failure = l10n.registerUnavailable);
        case 'email_in_use':
          setState(() => _failure = l10n.registerEmailInUse);
        case 'already_registered' || 'email_not_verified':
          await session.refresh();
        default:
          setState(() => _failure = problemMessage(l10n, problem));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return AuthScaffold(
      title: l10n.registerTitle,
      children: <Widget>[
        Text(l10n.registerBody, style: textTheme.bodyLarge),
        formGap,
        if (_failure != null) FormNotice.error(_failure!),
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              LabeledTextField(
                label: l10n.registerFullNameLabel,
                controller: _fullName,
                errorText: _fullNameError,
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.next,
                autofillHints: const <String>[AutofillHints.name],
              ),
              formGap,
              LabeledTextField(
                label: l10n.mobileNumberLabel,
                controller: _phone,
                helperText: l10n.registerPhoneHelper,
                errorText: _phoneError,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                autofillHints: const <String>[AutofillHints.telephoneNumber],
              ),
            ],
          ),
        ),
        const SizedBox(height: CimhansSpacing.lg),
        documentsSection(l10n),
        formGap,
        BusyFilledButton(
          label: l10n.registerSubmit,
          busy: _busy,
          onPressed: documents?.isNotEmpty ?? false ? _submit : null,
        ),
        const SizedBox(height: CimhansSpacing.md),
        Text(l10n.registerStaffNote, style: textTheme.bodyMedium),
        const SizedBox(height: CimhansSpacing.xs),
        TextButton(
          onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          child: Text(l10n.actionSignOut),
        ),
      ],
    );
  }
}

/// AUTH-03: accepts a staff invitation for the verified sign-in. The role comes from the
/// invitation, granted by the person who invited; the app offers no choice of role.
class InvitationAcceptance extends ConsumerStatefulWidget {
  const InvitationAcceptance({super.key, required this.token});

  final String token;

  @override
  ConsumerState<InvitationAcceptance> createState() =>
      _InvitationAcceptanceState();
}

class _InvitationAcceptanceState extends ConsumerState<InvitationAcceptance>
    with _CurrentDocuments<InvitationAcceptance> {
  bool _busy = false;
  String? _failure;

  Future<void> _accept() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _failure = null);
    final documentIds = acceptedDocumentIds();
    if (documentIds == null) {
      return;
    }
    setState(() => _busy = true);
    final session = ref.read(sessionProvider.notifier);
    final invitation = ref.read(pendingInvitationProvider.notifier);
    try {
      final me = await callApi(
        () => ref
            .read(cimhansApiProvider)
            .auth
            .authAcceptInvitation(
              body: api.AcceptInvitationDto(
                token: widget.token,
                preferredLanguage: _CurrentDocuments.language,
                acceptedConsentDocumentIds: documentIds,
              ),
            ),
      );
      invitation.clear();
      session.accept(me);
    } on ApiProblem catch (problem) {
      if (!mounted) {
        return;
      }
      switch (problem.code) {
        case 'invitation_invalid':
          setState(() => _failure = l10n.invitationInvalid);
        case 'invitation_email_mismatch':
          setState(() => _failure = l10n.invitationEmailMismatch);
        case 'consents_outdated':
          setState(() => _failure = l10n.documentsChanged);
          await loadDocuments();
        case 'registration_unavailable':
          setState(() => _failure = l10n.registerUnavailable);
        case 'already_registered' || 'email_not_verified':
          invitation.clear();
          await session.refresh();
        default:
          setState(() => _failure = problemMessage(l10n, problem));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AuthScaffold(
      title: l10n.invitationTitle,
      children: <Widget>[
        Text(
          l10n.invitationAcceptBody,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        formGap,
        if (_failure != null) FormNotice.error(_failure!),
        documentsSection(l10n),
        formGap,
        BusyFilledButton(
          label: l10n.invitationAccept,
          busy: _busy,
          onPressed: documents?.isNotEmpty ?? false ? _accept : null,
        ),
        const SizedBox(height: CimhansSpacing.xs),
        TextButton(
          onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          child: Text(l10n.actionSignOut),
        ),
      ],
    );
  }
}
