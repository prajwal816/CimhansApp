import 'package:cimhans_care/core/auth/auth_gateway.dart';
import 'package:cimhans_care/core/config/app_config.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// First screen when nobody is signed in: sign in, or create a parent account. Staff accounts
/// exist only through an invitation (AUTH-03), so there is no account-type choice here. Builds
/// without sign-in (staging and prod until decision D3) say that sign-in is not available.
class WelcomePage extends ConsumerWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final signInAvailable = ref.watch(authGatewayProvider).available;
    final showDevTools =
        kDevToolsCompiledIn && ref.watch(appConfigProvider).isDev;
    final onBrandText = textTheme.bodyLarge?.copyWith(color: palette.onBrand);
    final onBrandButton = OutlinedButton.styleFrom(
      foregroundColor: palette.onBrand,
      side: BorderSide(color: palette.onBrand),
    );

    return Scaffold(
      backgroundColor: palette.brand,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: CimhansSpacing.pagePadding(context),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const BrandLogo(height: 40),
                  const SizedBox(height: CimhansSpacing.xl),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.welcomeTitle,
                      style: textTheme.headlineMedium?.copyWith(
                        color: palette.onBrand,
                      ),
                    ),
                  ),
                  const SizedBox(height: CimhansSpacing.sm),
                  if (!signInAvailable)
                    Text(l10n.welcomeBody, style: onBrandText)
                  else ...<Widget>[
                    Text(l10n.welcomeSignInBody, style: onBrandText),
                    const SizedBox(height: CimhansSpacing.lg),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.onBrand,
                          foregroundColor: palette.brand,
                        ),
                        onPressed: () => context.go(AppPaths.signIn),
                        child: Text(l10n.welcomeSignIn),
                      ),
                    ),
                    const SizedBox(height: CimhansSpacing.sm),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: onBrandButton,
                        onPressed: () => context.go(AppPaths.signUp),
                        child: Text(l10n.welcomeCreateAccount),
                      ),
                    ),
                    const SizedBox(height: CimhansSpacing.md),
                    Text(
                      l10n.welcomeStaffNote,
                      style: textTheme.bodyMedium?.copyWith(
                        color: palette.onBrand,
                      ),
                    ),
                  ],
                  if (showDevTools) ...<Widget>[
                    const SizedBox(height: CimhansSpacing.xl),
                    Text(
                      l10n.welcomeDeveloperTools,
                      style: textTheme.titleMedium?.copyWith(
                        color: palette.onBrand,
                      ),
                    ),
                    const SizedBox(height: CimhansSpacing.xs),
                    Wrap(
                      spacing: CimhansSpacing.xs,
                      runSpacing: CimhansSpacing.xs,
                      children: <Widget>[
                        OutlinedButton(
                          style: onBrandButton,
                          onPressed: () => context.go(AppPaths.devGallery),
                          child: Text(l10n.galleryTitle),
                        ),
                        OutlinedButton(
                          style: onBrandButton,
                          onPressed: () => context.go(AppPaths.devDiagnostics),
                          child: Text(l10n.diagnosticsTitle),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
