import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Checks rules of `AGENTS.md` and `docs/06-ui-spec.md` that a reviewer could miss.
void main() {
  final sources = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .where((file) => !_isUnder(file, 'lib/l10n/generated'))
      .toList();

  test('there are sources to check', () {
    expect(sources, isNotEmpty);
  });

  test('no colour or font-size literals outside lib/core/design_system/', () {
    final forbidden = <RegExp>[
      RegExp(r'Color\(0x'),
      RegExp(r'Color\.from(ARGB|RGBO)\('),
      RegExp(r'\bColors\.'),
      RegExp(r'\bfontSize\s*:'),
    ];
    final offences = <String>[
      for (final file in sources)
        if (!_isUnder(file, 'lib/core/design_system'))
          for (final (index, line) in file.readAsLinesSync().indexed)
            if (forbidden.any((pattern) => pattern.hasMatch(line)))
              '${file.path}:${index + 1}: ${line.trim()}',
    ];
    expect(offences, isEmpty);
  });

  test(
    'no hard-coded interface text: visible strings come from the ARB files',
    () {
      final literalText = RegExp(
        r'''\b(Text|Tooltip)\(\s*['"]|\b(semanticLabel|semanticsLabel|tooltip|labelText|hintText|helperText|errorText|label)\s*:\s*['"]''',
      );
      final offences = <String>[
        for (final file in sources)
          for (final (index, line) in file.readAsLinesSync().indexed)
            if (literalText.hasMatch(line))
              '${file.path}:${index + 1}: ${line.trim()}',
      ];
      expect(offences, isEmpty);
    },
  );

  test('nothing is stored in shared preferences or browser storage', () {
    final storage = RegExp(
      r'shared_preferences|SharedPreferences|localStorage|sessionStorage',
    );
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(storage.hasMatch(pubspec), isFalse);
    final offences = <String>[
      for (final file in sources)
        if (storage.hasMatch(file.readAsStringSync())) file.path,
    ];
    expect(offences, isEmpty);
  });

  test('no analytics, crash-reporting or advertising SDKs', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    for (final sdk in <String>[
      'firebase_analytics',
      'firebase_crashlytics',
      'sentry',
      'google_mobile_ads',
      'amplitude',
      'mixpanel',
      'segment',
      'datadog',
    ]) {
      expect(pubspec.contains(sdk), isFalse, reason: sdk);
    }
  });

  test(
    'the web app loads nothing from third-party servers (06-ui-spec §4)',
    () {
      // Glyphs that the bundled fonts lack would come from fonts.gstatic.com by default.
      final bootstrap = File('web/flutter_bootstrap.js').readAsStringSync();
      final fallback = RegExp(r'''fontFallbackBaseUrl:\s*['"]([^'"]+)['"]''')
          .firstMatch(bootstrap);
      expect(fallback, isNotNull, reason: 'set fontFallbackBaseUrl');
      expect(
        Uri.parse(fallback!.group(1)!).hasScheme,
        isFalse,
        reason: 'fontFallbackBaseUrl must be a path on the app origin',
      );
      // The web engine downloads its last-resort family unless the app bundles one.
      expect(
        File('pubspec.yaml').readAsStringSync(),
        contains(RegExp(r'^\s*- family: Roboto\s*$', multiLine: true)),
      );
      // CanvasKit comes from a Google CDN unless the build bundles it.
      for (final script in <String>[
        'tool/build_release.sh',
        'tool/build_release.ps1',
      ]) {
        expect(
          File(script).readAsStringSync(),
          contains('--no-web-resources-cdn'),
          reason: script,
        );
      }
      expect(
        RegExp(r'''(src|href)\s*=\s*["']https?://''')
            .hasMatch(File('web/index.html').readAsStringSync()),
        isFalse,
        reason: 'web/index.html must not load external resources',
      );
    },
  );

  test('no role switcher: nothing in the app sets or changes the account type', () {
    final switching = RegExp(
      r'accountType\s*=[^=>]|switchRole|switchAccount|selectRole|roleSwitcher',
      caseSensitive: false,
    );
    final offences = <String>[
      for (final file in sources)
        for (final (index, line) in file.readAsLinesSync().indexed)
          if (switching.hasMatch(line))
            '${file.path}:${index + 1}: ${line.trim()}',
    ];
    expect(offences, isEmpty);
  });
}

bool _isUnder(File file, String directory) =>
    file.path.replaceAll(r'\', '/').startsWith('$directory/');
