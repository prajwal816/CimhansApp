import 'package:cimhans_care/core/branding/brand_assets.dart';
import 'package:cimhans_care/core/design_system/tokens.dart';
import 'package:cimhans_care/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The official CIMHANS logo, for black backgrounds only (`docs/06-ui-spec.md` §2).
///
/// Shows the official file when it is bundled and otherwise the plain text "CIMHANS Care".
/// It never draws a substitute graphic: there is no other logo artwork in the app.
class BrandLogo extends ConsumerWidget {
  const BrandLogo({super.key, this.height = CimhansSizes.appBarLogoHeight});

  /// Height of the logo image. The text placeholder uses the title style instead.
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final placeholder = _TextPlaceholder(text: l10n.brandLogoPlaceholder);
    final available = ref.watch(brandAssetsAvailableProvider).value ?? false;
    if (!available) {
      return placeholder;
    }
    return Image.asset(
      BrandAssets.logo,
      height: height,
      fit: BoxFit.contain,
      semanticLabel: l10n.brandLogoLabel,
      errorBuilder: (context, error, stackTrace) => placeholder,
    );
  }
}

class _TextPlaceholder extends StatelessWidget {
  const _TextPlaceholder({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = CimhansPalette.of(context);
    // A logo does not grow with the text size; this stand-in follows the same rule as the
    // navigation labels so that it always fits the app bar.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: CimhansSizes.maxNavigationTextScale,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(color: palette.onBrand, fontWeight: FontWeight.w600),
      ),
    );
  }
}
