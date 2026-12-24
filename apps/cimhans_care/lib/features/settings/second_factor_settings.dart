import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/features/auth/phone_enrolment_form.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The signed-in account's second factors, from the identity provider. Not retried on its own:
/// a failure is shown where the list would be.
final secondFactorsProvider =
    FutureProvider.autoDispose<List<EnrolledSecondFactor>>(
      (ref) => ref.watch(authGatewayProvider).secondFactors(),
      retry: (_, _) => null,
    );

/// The second step at sign-in, in Settings (AUTH-04). Staff always have one and cannot remove
/// it here; parents may add one and remove it again.
class SecondFactorSettings extends ConsumerStatefulWidget {
  const SecondFactorSettings({super.key, required this.optional});

  /// True for parents, for whom the second factor is their choice.
  final bool optional;

  @override
  ConsumerState<SecondFactorSettings> createState() =>
      _SecondFactorSettingsState();
}

class _SecondFactorSettingsState extends ConsumerState<SecondFactorSettings> {
  bool _busy = false;
  String? _failure;

  Future<void> _remove() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmationDialog(
      context,
      title: l10n.settingsSecondFactorRemoveTitle,
      message: l10n.settingsSecondFactorRemoveMessage,
      confirmLabel: l10n.settingsSecondFactorRemoveConfirm,
      destructive: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      // If Firebase ends the sign-in as well, the session goes to the welcome screen.
      await ref.read(authGatewayProvider).removeSecondFactors();
    } on AuthFailure catch (failure) {
      if (mounted) {
        setState(() => _failure = authFailureMessage(l10n, failure.reason));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        ref.invalidate(secondFactorsProvider);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final factors = ref.watch(secondFactorsProvider);
    final enrolled = factors.value?.firstOrNull;
    final error = factors.error;
    final failure = _failure;
    final String? status = enrolled != null
        ? l10n.settingsSecondFactorOn(ending: enrolled.ending)
        : factors.hasValue && widget.optional
        ? l10n.settingsSecondFactorOff
        : null;
    // Each text a node of its own, in the order shown: merged into the list item, the text
    // below the heading became the item's own text, which screen readers read first.
    return Semantics(
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // A node of its own: in a list item, the heading would otherwise take in the text below
          // it, and the whole section would be read as one heading.
          Semantics(
            header: true,
            container: true,
            child: Text(
              l10n.settingsSecondFactorHeading,
              style: textTheme.titleMedium,
            ),
          ),
          buttonGap,
          if (error != null)
            FormNotice.error(
              authFailureMessage(
                l10n,
                error is AuthFailure
                    ? error.reason
                    : AuthFailureReason.unavailable,
              ),
            )
          else if (status != null)
            Text(status, style: textTheme.bodyMedium),
          if (!widget.optional)
            Text(l10n.settingsSecondFactorStaff, style: textTheme.bodyMedium),
          if (failure != null) ...<Widget>[
            buttonGap,
            FormNotice.error(failure),
          ],
          if (widget.optional && factors.hasValue && error == null) ...<Widget>[
            buttonGap,
            if (enrolled == null)
              OutlinedButton(
                onPressed: () => context.go(AppPaths.parentSecondFactor),
                child: Text(l10n.settingsSecondFactorAdd),
              )
            else
              OutlinedButton(
                onPressed: _busy ? null : _remove,
                child: Text(l10n.settingsSecondFactorRemove),
              ),
          ],
        ],
      ),
    );
  }
}

/// A parent adds a second factor from Settings. On success, Settings shows it.
class AddSecondFactorPage extends ConsumerWidget {
  const AddSecondFactorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    // A scroll view, not a one-item list: each text stays a node of its own for screen readers
    // (as in AuthScaffold), instead of all of them being read as part of the heading.
    return SingleChildScrollView(
      padding: CimhansSpacing.pagePadding(context),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Semantics(
                header: true,
                child: Text(
                  l10n.secondFactorTitle,
                  style: textTheme.headlineMedium,
                ),
              ),
              formGap,
              Text(l10n.secondFactorOptionalBody, style: textTheme.bodyLarge),
              formGap,
              PhoneEnrolmentForm(
                onEnrolled: () async {
                  ref.invalidate(secondFactorsProvider);
                  if (context.mounted) {
                    context.go(AppPaths.parentSettings);
                  }
                },
              ),
              buttonGap,
              TextButton(
                onPressed: () => context.go(AppPaths.parentSettings),
                child: Text(l10n.actionCancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
