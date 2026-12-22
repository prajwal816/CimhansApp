import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs before every test file in `test/golden/` (Flutter uses the nearest configuration file).
///
/// - Loads the bundled fonts (Noto Sans, Material Icons) so the golden images show real text.
///   The other tests keep Flutter's test font on purpose: its glyphs are solid boxes, which
///   gives `textContrastGuideline` exact colours (anti-aliased real glyphs do not) and makes
///   overflow checks stricter, because the boxes are wider than real letters.
/// - Compares golden images pixel by pixel only on the operating system that produced them
///   (`test/golden/goldens/GOLDEN_PLATFORM`): text rasterisation differs between Windows, macOS
///   and Linux. Elsewhere the images are still rendered, so overflow and layout errors still
///   fail the tests.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await _loadBundledFonts();
  final current = goldenFileComparator;
  if (current is LocalFileComparator) {
    goldenFileComparator = HostPlatformGoldenComparator(
      current.basedir.resolve('flutter_test_config.dart'),
    );
  }
  await testMain();
}

Future<void> _loadBundledFonts() async {
  final manifest = json.decode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<Object?>;
  for (final family in manifest.cast<Map<String, Object?>>()) {
    final loader = FontLoader(family['family']! as String);
    for (final font
        in (family['fonts']! as List<Object?>).cast<Map<String, Object?>>()) {
      loader.addFont(rootBundle.load(font['asset']! as String));
    }
    await loader.load();
  }
}

/// Golden comparator that checks pixels only on the platform the goldens were generated on.
final class HostPlatformGoldenComparator extends LocalFileComparator {
  HostPlatformGoldenComparator(super.testFile);

  /// Records which operating system produced the committed golden images.
  static final File platformMarker = File(
    'test/golden/goldens/GOLDEN_PLATFORM',
  );

  static String? _goldenPlatform() => platformMarker.existsSync()
      ? platformMarker.readAsStringSync().trim()
      : null;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) {
    if (_goldenPlatform() != Platform.operatingSystem) {
      return Future<bool>.value(true);
    }
    return super.compare(imageBytes, golden);
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {
    await super.update(golden, imageBytes);
    platformMarker
      ..createSync(recursive: true)
      ..writeAsStringSync('${Platform.operatingSystem}\n');
  }
}
