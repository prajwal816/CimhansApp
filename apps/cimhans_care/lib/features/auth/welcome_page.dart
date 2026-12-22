import 'package:cimhans_care/core/config/app_config.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:cimhans_care/core/routing/app_paths.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// First screen when nobody is signed in. Sign-in arrives in milestone M02; until then there is
/// deliberately no sign-in form, sample login or account-type choice here.
class WelcomePage extends ConsumerWidget {
  const WelcomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final palette = CimhansPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final showDevTools =
        kDevToolsCompiledIn && ref.watch(appConfigProvider).isDev;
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
                  Text(
                    l10n.welcomeBody,
                    style: textTheme.bodyLarge?.copyWith(
                      color: palette.onBrand,
                    ),
                  ),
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
