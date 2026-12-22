import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/api/api_providers.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// New versions of required documents are reviewed before anything else (AUTH-14). Shows the
/// documents `GET /me` lists as pending, in the account's language, and accepts exactly those.
class ConsentReviewPage extends ConsumerStatefulWidget {
  const ConsentReviewPage({super.key});

  @override
  ConsumerState<ConsentReviewPage> createState() => _ConsentReviewPageState();
}

class _ConsentReviewPageState extends ConsumerState<ConsentReviewPage> {
  List<api.ConsentDocumentDto>? _documents;
  ApiProblem? _problem;
  bool _accepted = false;
  bool _showMissingAcceptance = false;
  bool _busy = false;
  String? _failure;

  ConsentRequired? get _pending {
    final session = ref.read(sessionProvider);
    return session is ConsentRequired ? session : null;
  }

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _reload() {
    setState(() {
      _documents = null;
      _problem = null;
      _accepted = false;
    });
    return _fetch();
  }

  Future<void> _fetch() async {
    final pending = _pending;
    if (pending == null) {
      return;
    }
    try {
      final list = await callApi(
        () => ref
            .read(cimhansApiProvider)
            .consents
            .consentDocumentsCurrent(language: pending.language),
      );
      final documents = <api.ConsentDocumentDto>[
        for (final document in list.items)
          if (pending.pendingDocumentIds.contains(document.id)) document,
      ];
      if (documents.length != pending.pendingDocumentIds.length) {
        // The documents changed since GET /me: ask again which ones are pending.
        await ref.read(sessionProvider.notifier).refresh();
        return;
      }
      if (mounted) {
        setState(() => _documents = documents);
      }
    } on ApiProblem catch (problem) {
      if (mounted) {
        setState(() => _problem = problem);
      }
    }
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final documents = _documents;
    if (documents == null) {
      return;
    }
    if (!_accepted) {
      setState(() => _showMissingAcceptance = true);
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    final session = ref.read(sessionProvider.notifier);
    try {
      final me = await callApi(
        () => ref
            .read(cimhansApiProvider)
            .me
            .meAcceptConsents(
              body: api.AcceptConsentsDto(
                consentDocumentIds: <String>[
                  for (final document in documents) document.id,
                ],
              ),
            ),
      );
      session.accept(me);
    } on ApiProblem catch (problem) {
      if (!mounted) {
        return;
      }
      if (problem.code == 'consents_outdated') {
        setState(() => _failure = l10n.documentsChanged);
        await session.refresh();
      } else {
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
    final problem = _problem;
    final documents = _documents;
    return AuthScaffold(
      title: l10n.consentsTitle,
      children: <Widget>[
        Text(l10n.consentsBody, style: Theme.of(context).textTheme.bodyLarge),
        formGap,
        if (_failure != null) FormNotice.error(_failure!),
        if (problem != null)
          ErrorState(
            title: problemMessage(l10n, problem),
            requestId: problem.requestId,
            onRetry: _reload,
          )
        else if (documents == null)
          const LoadingSkeleton(lines: 6)
        else
          ConsentDocumentsView(
            documents: documents,
            accepted: _accepted,
            showHeading: false,
            showMissingAcceptance: _showMissingAcceptance,
            onAcceptedChanged: (value) => setState(() => _accepted = value),
          ),
        formGap,
        BusyFilledButton(
          label: l10n.consentsSubmit,
          busy: _busy,
          onPressed: documents == null ? null : _submit,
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
