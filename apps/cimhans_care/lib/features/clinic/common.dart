import 'dart:async';

import 'package:cimhans_api/cimhans_api.dart' as api;
import 'package:cimhans_care/core/api/api_problem.dart';
import 'package:cimhans_care/core/api/api_providers.dart';
import 'package:cimhans_care/core/api/data_changes.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/core/time/clinic_time.dart';
import 'package:cimhans_care/core/time/clock.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

// Shared pieces of the clinic management screens (M04). Everything they show comes from the
// API, which checks permissions and relationships itself; nothing is stored on the device: data
// lives in the state of the screen that shows it and is gone when the screen closes.

/// Items per page of the lists.
const int clinicPageSize = 20;

/// The API client of the signed-in user.
api.CimhansApi clinicApi(WidgetRef ref) => ref.read(cimhansApiProvider);

/// One page of a list: its items and where the next page starts (null: none).
typedef ListPage<T> = ({List<T> items, String? next});

/// Whether the signed-in user holds [permission]. Only decides what the app offers: the API
/// checks every permission itself.
bool holds(WidgetRef ref, String permission) =>
    switch (ref.watch(sessionProvider)) {
      SignedIn(:final permissions) => permissions.contains(permission),
      _ => false,
    };

/// What to tell the user about a failed request.
String clinicProblemMessage(AppLocalizations l10n, ApiProblem problem) {
  final message = switch (problem.code) {
    'reauthentication_required' => l10n.problemReauthenticate,
    'precondition_failed' => l10n.problemStale,
    'precondition_required' => l10n.problemStale,
    'already_exists' => l10n.problemAlreadyExists,
    'verified_guardian_required' => l10n.problemVerifiedGuardianRequired,
    'active_assignments' => l10n.problemActiveAssignments,
    'export_too_large' => l10n.problemExportTooLarge,
    'forbidden' => l10n.problemForbidden,
    'not_found' => l10n.problemNotFound,
    'approval_required' => l10n.problemApprovalRequired,
    'clinical_access_not_approved' => l10n.problemClinicalAccessNotApproved,
    'employee_inactive' => l10n.problemEmployeeInactive,
    'account_deactivated' => l10n.problemAccountDeactivated,
    'invalid_status_change' => l10n.problemInvalidStatusChange,
    _ => problemMessage(l10n, problem),
  };
  if (problem.errors.isEmpty) {
    return message;
  }
  // The API's reasons, as it gives them (English, like the clinic's other texts for now).
  final reasons = problem.errors
      .map((error) => error.message)
      .toSet()
      .join('; ');
  return l10n.problemWithReasons(message: message, reasons: reasons);
}

/// Lets the session react to a failure (signed out, account suspended…); true when it did.
Future<bool> recheckSession(WidgetRef ref, ApiProblem problem) =>
    ref.read(sessionProvider.notifier).recheckAfter(problem);

ApiProblem asProblem(Object error) =>
    error is ApiProblem ? error : ApiProblem.unexpectedResponse;

/// A screen of the clinic management area: a back link (for pages below a list), a heading
/// and the content, at a readable width.
class ClinicPage extends StatelessWidget {
  const ClinicPage({
    super.key,
    required this.title,
    required this.children,
    this.backLabel,
    this.backPath,
    this.actions = const <Widget>[],
    this.maxWidth = 840,
  });

  final String title;
  final List<Widget> children;
  final String? backLabel;
  final String? backPath;
  final List<Widget> actions;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    // The list tiles' own Material (as on the More page): during a page transition the route
    // paints a background between the page and the scaffold, which would otherwise hide the
    // ink of tiles placed outside a card.
    return Material(
      type: MaterialType.transparency,
      child: _content(context, textTheme),
    );
  }

  Widget _content(BuildContext context, TextTheme textTheme) {
    return SingleChildScrollView(
      padding: CimhansSpacing.pagePadding(context),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (backPath != null && backLabel != null) ...<Widget>[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => context.go(backPath!),
                    icon: const Icon(Icons.arrow_back),
                    label: Text(backLabel!),
                  ),
                ),
                buttonGap,
              ],
              // Its own node, as on the dashboards: merged with what follows, the heading and a
              // control would become one node, announced as a heading instead of the control.
              Semantics(
                container: true,
                header: true,
                headingLevel: 1,
                child: Text(title, style: textTheme.headlineMedium),
              ),
              if (actions.isNotEmpty) ...<Widget>[
                formGap,
                Wrap(
                  spacing: CimhansSpacing.xs,
                  runSpacing: CimhansSpacing.xs,
                  children: actions,
                ),
              ],
              formGap,
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// A titled group of content on a detail page.
class ClinicSection extends StatelessWidget {
  const ClinicSection({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: CimhansSpacing.md),
    child: CimhansCard(
      // Each text a node of its own, in the order shown. Merged into the card, the plain texts
      // became the card's own text, which screen readers read before the heading inside it.
      child: Semantics(
        explicitChildNodes: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // The trailing status or action beside the title, or below it when the screen
            // (or the text size) leaves no room.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: CimhansSpacing.xs,
              runSpacing: CimhansSpacing.xxs,
              children: <Widget>[
                // Its own node: a section with a single control (a drop-down, say) would otherwise
                // merge the two, and the control would be announced as the section's heading.
                Semantics(
                  container: true,
                  header: true,
                  headingLevel: 2,
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: CimhansSpacing.xs),
            ...children,
          ],
        ),
      ),
    ),
  );
}

/// A label and its value, one under the other on narrow screens.
class LabelValue extends StatelessWidget {
  const LabelValue(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: CimhansSpacing.xxs),
      child: MergeSemantics(
        child: Wrap(
          spacing: CimhansSpacing.xs,
          children: <Widget>[
            Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: palette.textSecondary,
              ),
            ),
            Text(value, style: textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}

/// Loads a record and shows its loading, error and not-found states; [builder] gets the record
/// and a way to load it again after a change.
class Loader<T> extends ConsumerStatefulWidget {
  const Loader({
    super.key,
    required this.load,
    required this.builder,
    this.notFoundPath,
  });

  final Future<T> Function(api.CimhansApi client) load;
  final Widget Function(BuildContext context, T value, VoidCallback reload)
  builder;

  /// Where "not found" leads back to.
  final String? notFoundPath;

  @override
  ConsumerState<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends ConsumerState<Loader<T>> {
  T? _value;
  ApiProblem? _problem;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
    ref.listenManual<int>(dataChangesProvider, (_, _) => _changedElsewhere());
  }

  /// A change made on another page: load again unless this is the page in use (which loads
  /// its own data again after its changes).
  void _changedElsewhere() {
    if (mounted && !isPageInUse(context)) {
      unawaited(_run());
    }
  }

  Future<void> _run() async {
    final generation = ++_generation;
    setState(() => _problem = null);
    try {
      final value = await callApi(() => widget.load(clinicApi(ref)));
      if (mounted && generation == _generation) {
        setState(() => _value = value);
      }
    } on ApiProblem catch (problem) {
      if (mounted && generation == _generation) {
        setState(() => _problem = problem);
        unawaited(ref.read(sessionProvider.notifier).recheckAfter(problem));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = _value;
    final problem = _problem;
    if (problem != null) {
      if (problem.status == 404) {
        final path = widget.notFoundPath;
        return NotFoundState(
          onAction: path == null ? null : () => context.go(path),
        );
      }
      return ErrorState(
        title: clinicProblemMessage(l10n, problem),
        requestId: problem.requestId,
        onRetry: _run,
      );
    }
    // While reloading after a change, the last value stays on screen.
    if (value == null) {
      return const LoadingSkeleton(lines: 4);
    }
    return widget.builder(context, value, () => unawaited(_run()));
  }
}

/// A list loaded page by page: the first page on open, more on request. Changing [key] (for
/// example after a filter or a change) starts again from the first page.
class PagedList<T> extends ConsumerStatefulWidget {
  const PagedList({
    super.key,
    required this.load,
    required this.itemBuilder,
    required this.emptyMessage,
    this.emptyIcon = Icons.inbox_outlined,
  });

  final Future<ListPage<T>> Function(api.CimhansApi client, String? cursor)
  load;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String emptyMessage;
  final IconData emptyIcon;

  @override
  ConsumerState<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends ConsumerState<PagedList<T>> {
  final List<T> _items = <T>[];
  String? _next;
  bool _loading = true;
  bool _loadedOnce = false;
  ApiProblem? _problem;
  // Only the newest load counts: loading again from the first page replaces a "show more"
  // still on its way.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load(null));
    ref.listenManual<int>(dataChangesProvider, (_, _) => _changedElsewhere());
  }

  /// A change made on another page: start again from the first page unless this is the page
  /// in use (which loads its own data again after its changes).
  void _changedElsewhere() {
    if (mounted && !isPageInUse(context)) {
      unawaited(_load(null));
    }
  }

  Future<void> _load(String? cursor) async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _problem = null;
    });
    try {
      final page = await callApi(() => widget.load(clinicApi(ref), cursor));
      if (!mounted || generation != _generation) {
        return;
      }
      setState(() {
        if (cursor == null) {
          _items.clear();
        }
        _items.addAll(page.items);
        _next = page.next;
        _loading = false;
        _loadedOnce = true;
      });
    } on ApiProblem catch (problem) {
      if (!mounted || generation != _generation) {
        return;
      }
      setState(() {
        _problem = problem;
        _loading = false;
      });
      unawaited(ref.read(sessionProvider.notifier).recheckAfter(problem));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final problem = _problem;
    if (!_loadedOnce) {
      if (problem != null) {
        return ErrorState(
          title: clinicProblemMessage(l10n, problem),
          requestId: problem.requestId,
          onRetry: () => _load(null),
        );
      }
      return const LoadingSkeleton(lines: 4);
    }
    if (_items.isEmpty) {
      return EmptyState(message: widget.emptyMessage, icon: widget.emptyIcon);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final item in _items) widget.itemBuilder(context, item),
        if (problem != null)
          NoticeBanner(
            message: clinicProblemMessage(l10n, problem),
            tone: StatusTone.error,
          ),
        if (_next != null)
          Padding(
            padding: const EdgeInsets.only(top: CimhansSpacing.xs),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                onPressed: _loading ? null : () => _load(_next),
                child: Text(l10n.listShowMore),
              ),
            ),
          ),
      ],
    );
  }
}

/// A row of a list: a title, lines under it, a status and an action to open it.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.lines = const <String>[],
    this.status,
    this.onTap,
  });

  final String title;
  final List<String> lines;
  final Widget? status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final card = CimhansCard(
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: textTheme.titleMedium),
                for (final line in lines)
                  Text(
                    line,
                    style: textTheme.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                if (status != null) ...<Widget>[
                  const SizedBox(height: CimhansSpacing.xxs),
                  status!,
                ],
              ],
            ),
          ),
          if (onTap != null) const Icon(Icons.chevron_right),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: CimhansSpacing.xs),
      child: card,
    );
  }
}

/// A search box that reports its text when the person submits it or pauses typing.
class SearchField extends StatefulWidget {
  const SearchField({super.key, required this.label, required this.onSearch});

  final String label;
  final ValueChanged<String> onSearch;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => widget.onSearch(value.trim()),
    );
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    decoration: InputDecoration(
      labelText: widget.label,
      prefixIcon: const Icon(Icons.search),
    ),
    textInputAction: TextInputAction.search,
    onChanged: _changed,
    onSubmitted: (value) {
      _debounce?.cancel();
      widget.onSearch(value.trim());
    },
  );
}

/// A drop-down of choices with an "Any" entry (null).
class FilterChoice<T> extends StatelessWidget {
  const FilterChoice({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.optionLabel,
    required this.onChanged,
    this.allowAny = true,
    this.enabled = true,
  });

  final String label;
  final T? value;
  final List<T> options;
  final String Function(T option) optionLabel;
  final ValueChanged<T?> onChanged;
  final bool allowAny;

  /// False while the choice must not change (for example while a form is being checked).
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return DropdownButtonFormField<T?>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: <DropdownMenuItem<T?>>[
        if (allowAny)
          DropdownMenuItem<T?>(value: null, child: Text(l10n.filterAny)),
        for (final option in options)
          DropdownMenuItem<T?>(value: option, child: Text(optionLabel(option))),
      ],
      onChanged: enabled ? onChanged : null,
    );
  }
}

/// Sends a change to the API and, once the API accepted it, lets the other pages that show
/// data load it again ([dataChangesProvider]). Fails with an [ApiProblem] as [callApi] does.
Future<T> sendChange<T>(
  WidgetRef ref,
  Future<T> Function(api.CimhansApi client) change,
) async {
  final changes = ref.read(dataChangesProvider.notifier);
  final result = await callApi(() => change(clinicApi(ref)));
  changes.changed();
  return result;
}

/// Runs a change on the API and tells the person how it went. A sign-in that is too old for a
/// protected change (step-up) gets an explanation and the way to sign in again. Completes with
/// the result, or null when the change failed.
Future<T?> runChange<T>(
  BuildContext context,
  WidgetRef ref,
  Future<T> Function(api.CimhansApi client) change, {
  String? done,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final result = await sendChange(ref, change);
    if (done != null) {
      messenger?.showSnackBar(SnackBar(content: Text(done)));
    }
    return result;
  } on ApiProblem catch (problem) {
    if (problem.code == 'reauthentication_required' && context.mounted) {
      final again = await showConfirmationDialog(
        context,
        title: l10n.stepUpTitle,
        message: l10n.stepUpMessage,
        confirmLabel: l10n.stepUpSignIn,
      );
      if (again) {
        await ref.read(sessionProvider.notifier).signOut();
      }
      return null;
    }
    if (!await ref.read(sessionProvider.notifier).recheckAfter(problem)) {
      messenger?.showSnackBar(
        SnackBar(content: Text(clinicProblemMessage(l10n, problem))),
      );
    }
    return null;
  }
}

/// Asks for a reason before an action that needs one (reject, revoke, end, deactivate…).
/// Completes with the trimmed reason, or null when cancelled.
Future<String?> showReasonDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? label,
  int minLength = 5,
  int maxLength = 500,
  bool destructive = false,
}) => showDialog<String>(
  context: context,
  builder: (context) => _ReasonDialog(
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    label: label,
    minLength: minLength,
    maxLength: maxLength,
    destructive: destructive,
  ),
);

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.label,
    required this.minLength,
    required this.maxLength,
    required this.destructive,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String? label;
  final int minLength;
  final int maxLength;
  final bool destructive;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final TextEditingController _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _confirm() {
    final l10n = AppLocalizations.of(context);
    final text = _reason.text.trim();
    if (text.length < widget.minLength || text.length > widget.maxLength) {
      setState(
        () => _error = l10n.reasonLength(
          min: widget.minLength,
          max: widget.maxLength,
        ),
      );
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(widget.message),
            formGap,
            LabeledTextField(
              label: widget.label ?? l10n.reasonLabel,
              controller: _reason,
              errorText: _error,
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        FilledButton(
          style: widget.destructive
              ? FilledButton.styleFrom(backgroundColor: palette.error)
              : null,
          onPressed: _confirm,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

/// The current instant, from the app's clock (which tests fix).
DateTime clinicNow(BuildContext context) =>
    ProviderScope.containerOf(context, listen: false).read(clockProvider)();

/// Today's date in the clinic (Asia/Kolkata), from the app's clock.
DateTime clinicToday(BuildContext context) =>
    ClinicTime.day(clinicNow(context));

/// Picks a calendar date (clinic dates, YYYY-MM-DD).
Future<String?> pickClinicDate(
  BuildContext context, {
  String? initial,
  required DateTime first,
  required DateTime last,
}) async {
  final today = clinicToday(context);
  final start = initial == null ? today : ClinicTime.calendarDate(initial);
  final picked = await showDatePicker(
    context: context,
    // Written as in India, day first ("dd/mm/yyyy" when typed), like every date the app shows.
    // Plain English would read a typed 03/04/2020 as 4 March (found on a phone, M04).
    locale: Locale(Localizations.localeOf(context).languageCode, 'IN'),
    // A keyboard that can type the "/". For the default (a date keyboard), the phone's own
    // keyboard showed digits only, and digits alone are no date the picker accepts (a Galaxy
    // A34, M04).
    keyboardType: TextInputType.text,
    initialDate: start.isBefore(first)
        ? first
        : (start.isAfter(last) ? last : start),
    firstDate: first,
    lastDate: last,
  );
  return picked == null ? null : isoDate(picked);
}

/// YYYY-MM-DD of a calendar day.
String isoDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// A calendar date from the API (YYYY-MM-DD) as people read it.
String readableDate(String isoDay, String locale) =>
    DateFormat('d MMM y', locale).format(ClinicTime.calendarDate(isoDay));

/// A date field that opens the date picker.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.first,
    required this.last,
    this.errorText,
    this.enabled = true,
  });

  final String label;
  final String? value;
  final ValueChanged<String> onChanged;
  final DateTime first;
  final DateTime last;
  final String? errorText;

  /// False while the date must not change (for example while a form is being checked).
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = value == null
        ? l10n.dateNotChosen
        : readableDate(value!, l10n.localeName);
    // A button for screen readers: with an error under it the field has a node of its own, and
    // the web would otherwise announce a "group".
    return Semantics(
      button: true,
      enabled: enabled,
      child: InkWell(
        onTap: enabled
            ? () async {
                final picked = await pickClinicDate(
                  context,
                  initial: value,
                  first: first,
                  last: last,
                );
                if (picked != null) {
                  onChanged(picked);
                }
              }
            : null,
        child: InputDecorator(
          decoration: InputDecoration(
            enabled: enabled,
            labelText: label,
            errorText: errorText,
            suffixIcon: const Icon(Icons.calendar_today_outlined),
          ),
          child: Text(text),
        ),
      ),
    );
  }
}

// ─── Labels ────────────────────────────────────────────────────────────────

String relationshipLabel(
  AppLocalizations l10n,
  api.GuardianRelationship value,
) => switch (value) {
  api.GuardianRelationship.mother => l10n.relationshipMother,
  api.GuardianRelationship.father => l10n.relationshipFather,
  api.GuardianRelationship.legalGuardian => l10n.relationshipLegalGuardian,
  api.GuardianRelationship.grandparent => l10n.relationshipGrandparent,
  api.GuardianRelationship.sibling => l10n.relationshipSibling,
  api.GuardianRelationship.otherFamily => l10n.relationshipOtherFamily,
  api.GuardianRelationship.caregiver => l10n.relationshipCaregiver,
  api.GuardianRelationship.other => l10n.relationshipOther,
};

String patientStatusLabel(AppLocalizations l10n, api.PatientStatus value) =>
    switch (value) {
      api.PatientStatus.prospective => l10n.patientStatusProspective,
      api.PatientStatus.active => l10n.patientStatusActive,
      api.PatientStatus.onHold => l10n.patientStatusOnHold,
      api.PatientStatus.discharged => l10n.patientStatusDischarged,
      api.PatientStatus.archived => l10n.patientStatusArchived,
    };

StatusTone patientStatusTone(api.PatientStatus value) => switch (value) {
  api.PatientStatus.prospective => StatusTone.info,
  api.PatientStatus.active => StatusTone.success,
  api.PatientStatus.onHold => StatusTone.warning,
  api.PatientStatus.discharged ||
  api.PatientStatus.archived => StatusTone.neutral,
};

Widget patientStatusChip(AppLocalizations l10n, api.PatientStatus value) =>
    StatusChip(
      label: patientStatusLabel(l10n, value),
      tone: patientStatusTone(value),
    );

String assignmentRoleLabel(AppLocalizations l10n, api.AssignmentRole value) =>
    switch (value) {
      api.AssignmentRole.primary => l10n.assignmentRolePrimary,
      api.AssignmentRole.secondary => l10n.assignmentRoleSecondary,
      api.AssignmentRole.assessor => l10n.assignmentRoleAssessor,
    };

String divisionLabel(
  AppLocalizations l10n,
  api.ServiceDivision value,
) => switch (value) {
  api.ServiceDivision.childDevelopmentCentre => l10n.divisionChildDevelopment,
  api.ServiceDivision.psychologyMemoryClinic => l10n.divisionPsychologyMemory,
  api.ServiceDivision.trainingInternships => l10n.divisionTraining,
  api.ServiceDivision.researchCsr => l10n.divisionResearch,
};

String accountStatusLabel(AppLocalizations l10n, api.UserStatus value) =>
    switch (value) {
      api.UserStatus.pendingVerification => l10n.accountStatusPending,
      api.UserStatus.active => l10n.accountStatusActive,
      api.UserStatus.suspended => l10n.accountStatusSuspended,
      api.UserStatus.deactivated => l10n.accountStatusDeactivated,
    };

StatusTone accountStatusTone(api.UserStatus value) => switch (value) {
  api.UserStatus.pendingVerification => StatusTone.info,
  api.UserStatus.active => StatusTone.success,
  api.UserStatus.suspended => StatusTone.warning,
  api.UserStatus.deactivated => StatusTone.neutral,
};

/// A role key (M02 role catalogue) as people read it; an unknown key is shown as it is.
String roleLabel(AppLocalizations l10n, String key) => switch (key) {
  'parent' => l10n.roleParent,
  'therapist' => l10n.roleTherapist,
  'clinical_supervisor' => l10n.roleClinicalSupervisor,
  'clinical_director' => l10n.roleClinicalDirector,
  'front_desk' => l10n.roleFrontDesk,
  'clinic_admin' => l10n.roleClinicAdmin,
  'billing_officer' => l10n.roleBillingOfficer,
  'super_admin' => l10n.roleSuperAdmin,
  _ => key,
};

/// Money in integer paise, shown in rupees; null = not published by the clinic.
String feeLabel(AppLocalizations l10n, int? paise) {
  if (paise == null) {
    return l10n.feeNotPublished;
  }
  final rupees = paise ~/ 100;
  final rest = paise % 100;
  return rest == 0
      ? l10n.feeRupees(amount: rupees.toString())
      : l10n.feeRupees(amount: '$rupees.${rest.toString().padLeft(2, '0')}');
}
