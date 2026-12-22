import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/session/session.dart';
import 'package:cimhans_care/features/auth/auth_widgets.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Shown while the app finds out who is signed in. Says what is happening, so that no spinner
/// stands alone (docs/06-ui-spec.md §7).
class SessionLoadingPage extends StatelessWidget {
  const SessionLoadingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    return Scaffold(
      backgroundColor: palette.brand,
      body: SafeArea(
        child: Center(
          child: Semantics(
            liveRegion: true,
            container: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const BrandLogo(height: 40),
                const SizedBox(height: CimhansSpacing.xl),
                ExcludeSemantics(
                  child: CircularProgressIndicator(color: palette.onBrand),
                ),
                const SizedBox(height: CimhansSpacing.md),
                Text(
                  l10n.loadingSignIn,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(color: palette.onBrand),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `GET /me` failed: an inactive account, no connection or a server problem. Offers to try
/// again and to sign out.
class SessionErrorPage extends ConsumerWidget {
  const SessionErrorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(sessionProvider);
    final problem = session is SessionFailed ? session.problem : null;
    final controller = ref.read(sessionProvider.notifier);
    return AuthScaffold(
      title: l10n.sessionErrorTitle,
      children: <Widget>[
        if (problem != null)
          ErrorState(
            title: problem.code == 'account_inactive'
                ? l10n.sessionErrorInactive
                : problemMessage(l10n, problem),
            requestId: problem.requestId,
            onRetry: controller.refresh,
          ),
        buttonGap,
        TextButton(
          onPressed: controller.signOut,
          child: Text(l10n.actionSignOut),
        ),
      ],
    );
  }
}
