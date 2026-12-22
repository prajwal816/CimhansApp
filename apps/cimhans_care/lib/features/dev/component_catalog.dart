import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Every design-system component in its states, with synthetic content only. Shown in the
/// `dev` design gallery and rendered by the golden tests.
class ComponentCatalog extends StatelessWidget {
  const ComponentCatalog({super.key});

  /// Synthetic request id for the error example.
  static const String sampleRequestId = 'sample-request-0001';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Section(
          title: l10n.galleryColours,
          child: Wrap(
            spacing: CimhansSpacing.sm,
            runSpacing: CimhansSpacing.sm,
            children: <Widget>[
              for (final MapEntry(key: name, value: color)
                  in palette.entries.entries)
                _Swatch(name: name, color: color),
            ],
          ),
        ),
        _Section(
          title: l10n.galleryTypography,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.gallerySampleHeadline, style: textTheme.headlineMedium),
              Text(l10n.gallerySampleTitle, style: textTheme.titleLarge),
              Text(l10n.gallerySampleTitle, style: textTheme.titleMedium),
              Text(l10n.gallerySampleBody, style: textTheme.bodyLarge),
              Text(l10n.gallerySampleBody, style: textTheme.bodyMedium),
              Text(l10n.gallerySampleLabel, style: textTheme.labelLarge),
              Text(l10n.gallerySampleLabel, style: textTheme.labelMedium),
            ],
          ),
        ),
        _Section(
          title: l10n.galleryButtons,
          child: Wrap(
            spacing: CimhansSpacing.xs,
            runSpacing: CimhansSpacing.xs,
            children: <Widget>[
              FilledButton(
                onPressed: () {},
                child: Text(l10n.gallerySamplePrimary),
              ),
              OutlinedButton(
                onPressed: () {},
                child: Text(l10n.gallerySampleSecondary),
              ),
              TextButton(onPressed: () {}, child: Text(l10n.gallerySampleText)),
              FilledButton(
                onPressed: null,
                child: Text(l10n.gallerySampleDisabled),
              ),
            ],
          ),
        ),
        _Section(
          title: l10n.galleryStatusChips,
          child: Wrap(
            spacing: CimhansSpacing.xs,
            runSpacing: CimhansSpacing.xs,
            children: <Widget>[
              StatusChip(label: l10n.statusAssigned, tone: StatusTone.neutral),
              StatusChip(label: l10n.statusSubmitted, tone: StatusTone.info),
              StatusChip(label: l10n.statusReviewed, tone: StatusTone.success),
              StatusChip(
                label: l10n.statusNeedsRevision,
                tone: StatusTone.warning,
              ),
              StatusChip(label: l10n.statusCompleted, tone: StatusTone.success),
              StatusChip(label: l10n.statusOverdue, tone: StatusTone.warning),
              StatusChip(
                label: l10n.statusCancelled,
                tone: StatusTone.neutral,
                icon: Icons.cancel_outlined,
              ),
            ],
          ),
        ),
        _Section(
          title: l10n.galleryTextFields,
          child: Column(
            children: <Widget>[
              LabeledTextField(
                label: l10n.gallerySampleFieldLabel,
                helperText: l10n.gallerySampleFieldHelper,
              ),
              const SizedBox(height: CimhansSpacing.md),
              LabeledTextField(
                label: l10n.gallerySampleFieldLabel,
                errorText: l10n.gallerySampleFieldError,
              ),
            ],
          ),
        ),
        _Section(
          title: l10n.galleryCards,
          child: CimhansCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.gallerySampleCardTitle, style: textTheme.titleMedium),
                const SizedBox(height: CimhansSpacing.xxs),
                Text(l10n.gallerySampleCardBody, style: textTheme.bodyMedium),
              ],
            ),
          ),
        ),
        _Section(
          title: l10n.galleryStates,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              CimhansCard(child: EmptyState(message: l10n.gallerySampleEmpty)),
              const SizedBox(height: CimhansSpacing.sm),
              CimhansCard(
                child: ErrorState(
                  title: l10n.gallerySampleErrorTitle,
                  requestId: sampleRequestId,
                  onRetry: () {},
                ),
              ),
              const SizedBox(height: CimhansSpacing.sm),
              const CimhansCard(child: NotFoundState()),
              const SizedBox(height: CimhansSpacing.sm),
              const OfflineBanner(),
              const SizedBox(height: CimhansSpacing.sm),
              const LoadingSkeleton(),
            ],
          ),
        ),
        _Section(
          title: l10n.galleryDialogs,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ConfirmationDialog(
                title: l10n.gallerySampleDialogTitle,
                message: l10n.gallerySampleDialogMessage,
                confirmLabel: l10n.gallerySampleDialogConfirm,
              ),
              const SizedBox(height: CimhansSpacing.xs),
              OutlinedButton(
                onPressed: () => showConfirmationDialog(
                  context,
                  title: l10n.gallerySampleDialogTitle,
                  message: l10n.gallerySampleDialogMessage,
                  confirmLabel: l10n.gallerySampleDialogConfirm,
                ),
                child: Text(l10n.galleryOpenDialog),
              ),
            ],
          ),
        ),
        _Section(
          title: l10n.galleryLogo,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.brand,
              borderRadius: const BorderRadius.all(
                Radius.circular(CimhansRadius.card),
              ),
            ),
            child: const Padding(
              padding: EdgeInsets.all(CimhansSpacing.lg),
              child: Align(
                alignment: Alignment.centerLeft,
                child: BrandLogo(height: 40),
              ),
            ),
          ),
        ),
        _Section(
          title: l10n.galleryNotices,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              NoticeBanner(
                message: l10n.gallerySampleNoticeInfo,
                tone: StatusTone.info,
              ),
              const SizedBox(height: CimhansSpacing.sm),
              NoticeBanner(
                message: l10n.gallerySampleNoticeSuccess,
                tone: StatusTone.success,
              ),
              const SizedBox(height: CimhansSpacing.sm),
              NoticeBanner(
                title: l10n.gallerySampleNoticeWarningTitle,
                message: l10n.gallerySampleNoticeWarning,
                tone: StatusTone.warning,
              ),
              const SizedBox(height: CimhansSpacing.sm),
              NoticeBanner(
                message: l10n.gallerySampleNoticeError,
                tone: StatusTone.error,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: CimhansSpacing.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        const SizedBox(height: CimhansSpacing.sm),
        child,
      ],
    ),
  );
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.name, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final palette = CimhansPalette.of(context);
    // No fixed width: a long token name widens its column instead of breaking mid-word.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: palette.outline),
            borderRadius: const BorderRadius.all(
              Radius.circular(CimhansRadius.input),
            ),
          ),
          child: const SizedBox(height: CimhansSpacing.xxl, width: 104),
        ),
        const SizedBox(height: CimhansSpacing.xxs),
        // Token names are identifiers from the design system, not interface text.
        Text(name, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}
