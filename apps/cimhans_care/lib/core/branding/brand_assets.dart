import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The official CIMHANS logo files the app bundles, once CIMHANS supplies them (decision D1).
///
/// `tool/check_branding.dart` lists the same files; release builds fail while they are missing.
abstract final class BrandAssets {
  /// Full logo (symbol and lettering), white on transparent.
  static const String logo = 'assets/branding/cimhans-logo-1024.png';

  /// Symbol only, white on transparent.
  static const String symbol = 'assets/branding/cimhans-symbol-1024.png';
}

/// Whether the official logo is bundled in this build.
final brandAssetsAvailableProvider = FutureProvider<bool>((ref) async {
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return manifest.listAssets().contains(BrandAssets.logo);
  } on Object {
    // No manifest means no logo: show the text placeholder rather than fail.
    return false;
  }
});
