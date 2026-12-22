import 'package:cimhans_care/core/design_system/tokens.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Nothing to show yet: one sentence about what will appear and, if useful, one action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.icon = Icons.inbox_outlined,
  }) : assert(
         (actionLabel == null) == (onAction == null),
         'Give both actionLabel and onAction.',
       );

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData icon;

  @override
  Widget build(BuildContext context) => _StateLayout(
    icon: icon,
    title: message,
    action: actionLabel == null
        ? null
        : OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
  );
}

/// A request failed: the problem's title, a retry button and, for support, the request id.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.title,
    this.onRetry,
    this.requestId,
  });

  /// The `title` of the problem returned by the API.
  final String title;
  final VoidCallback? onRetry;
  final String? requestId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    return _StateLayout(
      icon: Icons.error_outline,
      iconColor: palette.error,
      title: title,
      liveRegion: true,
      action: onRetry == null
          ? null
          : FilledButton(onPressed: onRetry, child: Text(l10n.actionRetry)),
      footer: requestId == null
          ? null
          : Text(
              l10n.errorReference(requestId: requestId!),
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: palette.textSecondary),
            ),
    );
  }
}

/// Unknown address or a record the user may not see. Never says which of the two it is.
class NotFoundState extends StatelessWidget {
  const NotFoundState({super.key, this.onAction});

  /// Leads back to the user's start screen.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _StateLayout(
      icon: Icons.search_off,
      title: l10n.notFoundTitle,
      action: onAction == null
          ? null
          : FilledButton(onPressed: onAction, child: Text(l10n.notFoundAction)),
    );
  }
}

/// Shown while the device is offline. Reading stays possible; writes are disabled, not queued.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border.all(color: palette.warning),
          borderRadius: const BorderRadius.all(
            Radius.circular(CimhansRadius.card),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(CimhansSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(Icons.cloud_off_outlined, color: palette.warning),
              const SizedBox(width: CimhansSpacing.sm),
              Expanded(
                child: Text(
                  l10n.offlineMessage,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Placeholder shapes in the form of the content while it loads. Static, so it respects
/// "reduce motion".
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({super.key, this.lines = 3});

  final int lines;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    return Semantics(
      label: l10n.loadingLabel,
      container: true,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (var i = 0; i < lines; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: CimhansSpacing.xs),
                child: FractionallySizedBox(
                  widthFactor: i == lines - 1 ? 0.6 : 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.divider,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(CimhansRadius.input),
                      ),
                    ),
                    child: const SizedBox(height: CimhansSpacing.md),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StateLayout extends StatelessWidget {
  const _StateLayout({
    required this.icon,
    required this.title,
    this.iconColor,
    this.action,
    this.footer,
    this.liveRegion = false,
  });

  final IconData icon;
  final Color? iconColor;
  final String title;
  final Widget? action;
  final Widget? footer;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) {
    final palette = CimhansPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(CimhansSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: CimhansSpacing.xxl,
              color: iconColor ?? palette.textSecondary,
            ),
            const SizedBox(height: CimhansSpacing.md),
            Semantics(
              liveRegion: liveRegion,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (action != null) ...<Widget>[
              const SizedBox(height: CimhansSpacing.md),
              action!,
            ],
            if (footer != null) ...<Widget>[
              const SizedBox(height: CimhansSpacing.sm),
              footer!,
            ],
          ],
        ),
      ),
    );
  }
}
