import 'dart:async';

import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/api/api_providers.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// Privacy requests in Settings (AUTH-13): the person's own requests and a form for a new one.
// The API records them (`/me/privacy-requests`); the clinic handles them from M07. How it
// handles them and how long that takes is the clinic's decision (D10), so the app promises
// neither.

/// The kinds a person chooses from: those of AUTH-13. The API also records `erasure` and
/// `nomination`; requests of those kinds, made some other way, are still listed.
const List<api.PrivacyRequestKind> offeredPrivacyRequestKinds =
    <api.PrivacyRequestKind>[
      api.PrivacyRequestKind.access,
      api.PrivacyRequestKind.correction,
      api.PrivacyRequestKind.accountDeletion,
      api.PrivacyRequestKind.consentWithdrawal,
      api.PrivacyRequestKind.grievance,
    ];

/// The longest description the API accepts (`CreatePrivacyRequestDto.details`). Counted like
/// the API counts it: UTF-16 code units of the trimmed text.
const int privacyRequestDetailsMaxLength = 4000;

/// Requests per page of the history.
const int privacyRequestPageSize = 20;

String privacyRequestKindLabel(
  AppLocalizations l10n,
  api.PrivacyRequestKind kind,
) => switch (kind) {
  api.PrivacyRequestKind.access => l10n.privacyKindAccess,
  api.PrivacyRequestKind.correction => l10n.privacyKindCorrection,
  api.PrivacyRequestKind.erasure => l10n.privacyKindErasure,
  api.PrivacyRequestKind.accountDeletion => l10n.privacyKindAccountDeletion,
  api.PrivacyRequestKind.consentWithdrawal => l10n.privacyKindConsentWithdrawal,
  api.PrivacyRequestKind.grievance => l10n.privacyKindGrievance,
  api.PrivacyRequestKind.nomination => l10n.privacyKindNomination,
};

/// What choosing [kind] asks for; null for the kinds the app does not offer.
Widget? _kindHelp(AppLocalizations l10n, api.PrivacyRequestKind kind) {
  final help = switch (kind) {
    api.PrivacyRequestKind.access => l10n.privacyKindAccessHelp,
    api.PrivacyRequestKind.correction => l10n.privacyKindCorrectionHelp,
    api.PrivacyRequestKind.accountDeletion =>
      l10n.privacyKindAccountDeletionHelp,
    api.PrivacyRequestKind.consentWithdrawal =>
      l10n.privacyKindConsentWithdrawalHelp,
    api.PrivacyRequestKind.grievance => l10n.privacyKindGrievanceHelp,
    api.PrivacyRequestKind.erasure || api.PrivacyRequestKind.nomination => null,
  };
  return help == null ? null : Text(help);
}

String privacyRequestStatusLabel(
  AppLocalizations l10n,
  api.PrivacyRequestStatus status,
) => switch (status) {
  api.PrivacyRequestStatus.submitted => l10n.privacyStatusSubmitted,
  api.PrivacyRequestStatus.inReview => l10n.privacyStatusInReview,
  api.PrivacyRequestStatus.completed => l10n.privacyStatusCompleted,
  api.PrivacyRequestStatus.rejected => l10n.privacyStatusRejected,
  api.PrivacyRequestStatus.withdrawn => l10n.privacyStatusWithdrawn,
};

StatusTone _statusTone(api.PrivacyRequestStatus status) => switch (status) {
  api.PrivacyRequestStatus.submitted => StatusTone.info,
  api.PrivacyRequestStatus.inReview => StatusTone.warning,
  api.PrivacyRequestStatus.completed => StatusTone.success,
  api.PrivacyRequestStatus.rejected => StatusTone.error,
  api.PrivacyRequestStatus.withdrawn => StatusTone.neutral,
};

/// The requests loaded so far, newest first, and whether there are earlier ones.
@immutable
final class PrivacyRequestHistory {
  const PrivacyRequestHistory({
    required this.items,
    required this.nextCursor,
    this.loadingMore = false,
    this.moreProblem,
  });

  final List<api.PrivacyRequestDto> items;

  /// Where the next (earlier) page starts; null when every request is loaded.
  final String? nextCursor;

  final bool loadingMore;

  /// Why the last "earlier requests" call failed, if it did.
  final ApiProblem? moreProblem;
}

/// The signed-in user's privacy requests. The API returns only the caller's own.
class PrivacyRequestsController extends AsyncNotifier<PrivacyRequestHistory> {
  api.CimhansApi get _api => ref.read(cimhansApiProvider);

  @override
  Future<PrivacyRequestHistory> build() async {
    final page = await callApi(
      () => _api.me.mePrivacyRequestsList(limit: privacyRequestPageSize),
    );
    return PrivacyRequestHistory(
      items: page.items,
      nextCursor: page.nextCursor,
    );
  }

  /// Adds the next page of earlier requests.
  Future<void> loadMore() async {
    final current = state.value;
    final cursor = current?.nextCursor;
    if (current == null || cursor == null || current.loadingMore) {
      return;
    }
    state = AsyncData<PrivacyRequestHistory>(
      PrivacyRequestHistory(
        items: current.items,
        nextCursor: cursor,
        loadingMore: true,
      ),
    );
    try {
      final page = await callApi(
        () => _api.me.mePrivacyRequestsList(
          limit: privacyRequestPageSize,
          cursor: cursor,
        ),
      );
      if (ref.mounted) {
        state = AsyncData<PrivacyRequestHistory>(
          PrivacyRequestHistory(
            items: <api.PrivacyRequestDto>[...current.items, ...page.items],
            nextCursor: page.nextCursor,
          ),
        );
      }
    } on ApiProblem catch (problem) {
      if (ref.mounted) {
        state = AsyncData<PrivacyRequestHistory>(
          PrivacyRequestHistory(
            items: current.items,
            nextCursor: cursor,
            moreProblem: problem,
          ),
        );
      }
    }
  }
}

/// Not retried on its own: a failure is shown with a "Try again" button.
final privacyRequestsProvider =
    AsyncNotifierProvider.autoDispose<
      PrivacyRequestsController,
      PrivacyRequestHistory
    >(PrivacyRequestsController.new, retry: (_, _) => null);

/// The "Privacy and data" part of Settings, for accounts that may send privacy requests.
class PrivacySettingsSection extends StatelessWidget {
  const PrivacySettingsSection({super.key, required this.area});

  /// The shell the Settings belong to.
  final AccountType area;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    // Each text a node of its own, in the order shown, as in SecondFactorSettings.
    return Semantics(
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // A node of its own, as in SecondFactorSettings: inside a list item the heading would
          // otherwise take in the text below it.
          Semantics(
            header: true,
            container: true,
            child: Text(
              l10n.settingsPrivacyHeading,
              style: textTheme.titleMedium,
            ),
          ),
          buttonGap,
          Text(l10n.settingsPrivacyBody, style: textTheme.bodyMedium),
          buttonGap,
          OutlinedButton(
            onPressed: () => context.go(AppPaths.privacyRequestsOf(area)),
            child: Text(l10n.settingsPrivacyRequests),
          ),
        ],
      ),
    );
  }
}

/// One column of at most [maxWidth], scrolling. A scroll view rather than a list, so that every
/// text stays a node of its own for screen readers.
class _PageColumn extends StatelessWidget {
  const _PageColumn({required this.children});

  static const double maxWidth = 640;

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: CimhansSpacing.pagePadding(context),
    child: Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

class _BackLink extends StatelessWidget {
  const _BackLink({required this.label, required this.path});

  final String label;
  final String path;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton.icon(
      onPressed: () => context.go(path),
      icon: const Icon(Icons.arrow_back),
      label: Text(label),
    ),
  );
}

/// Placeholder until the clinic confirms how it handles requests (D10), marked as such.
class _HandlingNotice extends StatelessWidget {
  const _HandlingNotice();

  @override
  Widget build(BuildContext context) => NoticeBanner(
    message: AppLocalizations.of(context).privacyRequestsHandlingPlaceholder,
    // Not neutral: its empty-circle icon would look like one more radio button on the form.
    tone: StatusTone.info,
  );
}

/// The person's privacy requests, newest first, and the way to a new one.
class PrivacyRequestsPage extends ConsumerWidget {
  const PrivacyRequestsPage({super.key, required this.area});

  final AccountType area;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    // A sign-in that ended or an account that was deactivated meanwhile: the session decides
    // where to go.
    ref.listen<AsyncValue<PrivacyRequestHistory>>(privacyRequestsProvider, (
      previous,
      next,
    ) {
      final problem = next.error ?? next.value?.moreProblem;
      if (problem is ApiProblem) {
        unawaited(ref.read(sessionProvider.notifier).recheckAfter(problem));
      }
    });
    final history = ref.watch(privacyRequestsProvider);
    return _PageColumn(
      children: <Widget>[
        _BackLink(
          label: l10n.privacyRequestsBackToSettings,
          path: AppPaths.settingsOf(area),
        ),
        buttonGap,
        Semantics(
          header: true,
          child: Text(
            l10n.privacyRequestsTitle,
            style: textTheme.headlineMedium,
          ),
        ),
        formGap,
        Text(l10n.privacyRequestsIntro, style: textTheme.bodyLarge),
        formGap,
        const _HandlingNotice(),
        formGap,
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            onPressed: () => context.go(AppPaths.newPrivacyRequestOf(area)),
            child: Text(l10n.privacyRequestsNew),
          ),
        ),
        const SizedBox(height: CimhansSpacing.xl),
        Semantics(
          header: true,
          child: Text(
            l10n.privacyRequestsHistoryHeading,
            style: textTheme.titleLarge,
          ),
        ),
        formGap,
        ...history.when(
          data: (value) => value.items.isEmpty
              ? <Widget>[
                  EmptyState(
                    message: l10n.privacyRequestsEmpty,
                    icon: Icons.privacy_tip_outlined,
                  ),
                ]
              : _historyItems(context, ref, value),
          error: (error, _) {
            final problem = error is ApiProblem
                ? error
                : ApiProblem.unexpectedResponse;
            return <Widget>[
              ErrorState(
                title: problemMessage(l10n, problem),
                requestId: problem.requestId,
                onRetry: () => ref.invalidate(privacyRequestsProvider),
              ),
            ];
          },
          loading: () => const <Widget>[LoadingSkeleton(lines: 4)],
        ),
      ],
    );
  }

  List<Widget> _historyItems(
    BuildContext context,
    WidgetRef ref,
    PrivacyRequestHistory history,
  ) {
    final l10n = AppLocalizations.of(context);
    final moreProblem = history.moreProblem;
    return <Widget>[
      for (final request in history.items) ...<Widget>[
        PrivacyRequestCard(request: request),
        buttonGap,
      ],
      if (history.nextCursor != null) ...<Widget>[
        buttonGap,
        if (moreProblem != null)
          FormNotice.error(problemMessage(l10n, moreProblem)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton(
            onPressed: history.loadingMore
                ? null
                : () => unawaited(
                    ref.read(privacyRequestsProvider.notifier).loadMore(),
                  ),
            child: Text(l10n.privacyRequestsLoadMore),
          ),
        ),
      ],
    ];
  }
}

/// One request: what it asks for, its status, when it was sent and closed, the person's own
/// description, and the reference to quote to the clinic.
class PrivacyRequestCard extends StatelessWidget {
  const PrivacyRequestCard({super.key, required this.request});

  final api.PrivacyRequestDto request;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final locale = Localizations.localeOf(context).toString();
    final secondary = textTheme.bodyMedium?.copyWith(
      color: palette.textSecondary,
    );
    final details = request.details;
    final closedAt = request.closedAt;
    return CimhansCard(
      // Each line is read on its own, in the order shown. Merged into the card, the lines took on
      // the text field of a selectable reference, which the web exposes without its value.
      child: Semantics(
        explicitChildNodes: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: CimhansSpacing.sm,
              runSpacing: CimhansSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  privacyRequestKindLabel(l10n, request.kind),
                  style: textTheme.titleMedium,
                ),
                StatusChip(
                  label: privacyRequestStatusLabel(l10n, request.status),
                  tone: _statusTone(request.status),
                ),
              ],
            ),
            const SizedBox(height: CimhansSpacing.xs),
            Text(
              l10n.privacyRequestSentAt(
                date: ClinicTime.dateTime(request.createdAt, locale),
              ),
              style: secondary,
            ),
            if (closedAt != null)
              Text(
                l10n.privacyRequestClosedAt(
                  date: ClinicTime.dateTime(closedAt, locale),
                ),
                style: secondary,
              ),
            if (details != null && details.isNotEmpty) ...<Widget>[
              const SizedBox(height: CimhansSpacing.xs),
              Text(
                details,
                style: textTheme.bodyMedium,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: CimhansSpacing.xs),
            Text(
              l10n.privacyRequestReference(reference: request.id),
              style: textTheme.labelMedium?.copyWith(
                color: palette.textSecondary,
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => _copyReference(context),
                icon: const Icon(Icons.copy_outlined),
                label: Text(l10n.privacyRequestCopyReference),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Puts the reference on the clipboard, to quote to the clinic, and says whether that worked.
  Future<void> _copyReference(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var copied = true;
    try {
      await Clipboard.setData(ClipboardData(text: request.id));
    } on PlatformException {
      copied = false;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            copied
                ? l10n.privacyRequestReferenceCopied
                : l10n.privacyRequestReferenceNotCopied,
          ),
        ),
      );
  }
}

/// A new privacy request: what it asks for and, optionally, details. After sending, the page
/// shows what was recorded instead of the form, so it cannot be sent twice by accident.
class NewPrivacyRequestPage extends ConsumerStatefulWidget {
  const NewPrivacyRequestPage({super.key, required this.area});

  final AccountType area;

  @override
  ConsumerState<NewPrivacyRequestPage> createState() =>
      _NewPrivacyRequestPageState();
}

class _NewPrivacyRequestPageState extends ConsumerState<NewPrivacyRequestPage> {
  final TextEditingController _details = TextEditingController();
  api.PrivacyRequestKind? _kind;
  bool _showMissingKind = false;
  String? _detailsError;
  bool _busy = false;
  String? _failure;
  api.PrivacyRequestDto? _sent;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (_busy || _sent != null) {
      return;
    }
    final kind = _kind;
    final details = _details.text.trim();
    final tooLong = details.length > privacyRequestDetailsMaxLength;
    setState(() {
      _showMissingKind = kind == null;
      _detailsError = tooLong
          ? l10n.validationPrivacyRequestDetailsTooLong(
              max: privacyRequestDetailsMaxLength,
            )
          : null;
      _failure = null;
    });
    if (kind == null || tooLong) {
      return;
    }
    if (kind == api.PrivacyRequestKind.accountDeletion) {
      final confirmed = await showConfirmationDialog(
        context,
        title: l10n.privacyRequestDeleteTitle,
        message: l10n.privacyRequestDeleteMessage,
        confirmLabel: l10n.privacyRequestSubmit,
      );
      if (!confirmed || !mounted) {
        return;
      }
    }
    setState(() => _busy = true);
    try {
      final sent = await callApi(
        () => ref
            .read(cimhansApiProvider)
            .me
            .mePrivacyRequestsSubmit(
              body: api.CreatePrivacyRequestDto(
                kind: kind,
                details: details.isEmpty ? null : details,
              ),
            ),
      );
      ref.invalidate(privacyRequestsProvider);
      if (mounted) {
        setState(() => _sent = sent);
      }
    } on ApiProblem catch (problem) {
      if (!mounted) {
        return;
      }
      setState(() => _failure = problemMessage(l10n, problem));
      await ref.read(sessionProvider.notifier).recheckAfter(problem);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sent = _sent;
    return sent == null ? _form(context) : _confirmation(context, sent);
  }

  Widget _form(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final failure = _failure;
    final listPath = AppPaths.privacyRequestsOf(widget.area);
    return _PageColumn(
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            l10n.privacyRequestNewTitle,
            style: textTheme.headlineMedium,
          ),
        ),
        formGap,
        const _HandlingNotice(),
        const SizedBox(height: CimhansSpacing.lg),
        Semantics(
          header: true,
          child: Text(
            l10n.privacyRequestKindLabel,
            style: textTheme.titleMedium,
          ),
        ),
        buttonGap,
        RadioGroup<api.PrivacyRequestKind>(
          groupValue: _kind,
          onChanged: (kind) => setState(() {
            _kind = kind;
            _showMissingKind = false;
          }),
          child: Column(
            children: <Widget>[
              for (final kind in offeredPrivacyRequestKinds)
                RadioListTile<api.PrivacyRequestKind>(
                  value: kind,
                  enabled: !_busy,
                  contentPadding: EdgeInsets.zero,
                  title: Text(privacyRequestKindLabel(l10n, kind)),
                  subtitle: _kindHelp(l10n, kind),
                ),
            ],
          ),
        ),
        if (_showMissingKind && _kind == null)
          FormNotice.error(l10n.validationPrivacyRequestKind),
        formGap,
        LabeledTextField(
          label: l10n.privacyRequestDetailsLabel,
          controller: _details,
          helperText: l10n.privacyRequestDetailsHelp(
            max: privacyRequestDetailsMaxLength,
          ),
          errorText: _detailsError,
          keyboardType: TextInputType.multiline,
          maxLines: 6,
          enabled: !_busy,
          onChanged: (_) {
            if (_detailsError != null) {
              setState(() => _detailsError = null);
            }
          },
        ),
        const SizedBox(height: CimhansSpacing.lg),
        if (failure != null) FormNotice.error(failure),
        BusyFilledButton(
          label: l10n.privacyRequestSubmit,
          busy: _busy,
          onPressed: _submit,
        ),
        buttonGap,
        TextButton(
          onPressed: _busy ? null : () => context.go(listPath),
          child: Text(l10n.actionCancel),
        ),
      ],
    );
  }

  Widget _confirmation(BuildContext context, api.PrivacyRequestDto sent) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return _PageColumn(
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            l10n.privacyRequestSentTitle,
            style: textTheme.headlineMedium,
          ),
        ),
        formGap,
        FormNotice.success(l10n.privacyRequestSentBody),
        PrivacyRequestCard(request: sent),
        const SizedBox(height: CimhansSpacing.lg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: FilledButton(
            onPressed: () =>
                context.go(AppPaths.privacyRequestsOf(widget.area)),
            child: Text(l10n.privacyRequestBackToList),
          ),
        ),
      ],
    );
  }
}
