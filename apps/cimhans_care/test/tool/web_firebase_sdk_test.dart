import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

/// `web/firebase/` holds the Firebase JS SDK that FlutterFire would otherwise download from
/// www.gstatic.com (`web/firebase/README.md`, ADR-016). These tests keep the copy, the version
/// FlutterFire expects and the files that load it in step.
void main() {
  final version = _supportedFirebaseJsSdkVersion();
  const modules = <String>['firebase-app.js', 'firebase-auth.js'];
  final cdnApp = 'https://www.gstatic.com/firebasejs/$version/firebase-app.js';

  test('the vendored version is the one firebase_core_web expects', () {
    final vendored = Directory('web/firebase')
        .listSync()
        .whereType<Directory>()
        .map(
          (directory) => directory.path.replaceAll(r'\', '/').split('/').last,
        )
        .toSet();
    expect(
      vendored,
      <String>{version},
      reason:
          'firebase_core_web expects Firebase JS SDK $version: update web/firebase/ as '
          'web/firebase/README.md describes',
    );
  });

  test('the files are unmodified copies (SHA-256 as in the README)', () {
    final readme = File('web/firebase/README.md').readAsStringSync();
    for (final name in modules) {
      final row = RegExp(
        '`${RegExp.escape('$version/$name')}` \\| `([0-9a-f]{64})`',
      ).firstMatch(readme);
      expect(row, isNotNull, reason: 'README row for $name');
      final digest = sha256.convert(
        File('web/firebase/$version/$name').readAsBytesSync(),
      );
      expect(digest.toString(), row!.group(1), reason: name);
    }
  });

  test('only the vendored modules can be needed: the Firebase plugins are core '
      'and auth', () {
    // Every other FlutterFire plugin would load its own module from www.gstatic.com.
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final plugins = RegExp(
      r'^  ((?:firebase|cloud)_\w+):',
      multiLine: true,
    ).allMatches(pubspec).map((match) => match.group(1)).toSet();
    expect(plugins, <String>{'firebase_auth', 'firebase_core'});
  });

  test('flutter_bootstrap.js loads the vendored files and rules out the CDN fallback', () {
    final bootstrap = File('web/flutter_bootstrap.js').readAsStringSync();
    final imports = RegExp(r'''import\(\s*['"]([^'"]+)['"]\s*\)''')
        .allMatches(bootstrap)
        .map((match) => match.group(1))
        .toList();
    expect(imports, <String>[
      for (final name in modules) './firebase/$version/$name',
    ]);
    final ignored = RegExp(
      r'window\.flutterfire_ignore_scripts\s*=\s*\[([^\]]*)\]',
    ).firstMatch(bootstrap);
    expect(ignored, isNotNull, reason: 'set flutterfire_ignore_scripts');
    expect(
      RegExp(r'''['"](\w+)['"]''')
          .allMatches(ignored!.group(1)!)
          .map((match) => match.group(1)),
      containsAll(<String>['core', 'auth']),
    );
  });

  test('Firebase Auth starts without the pop-up and redirect resolver', () {
    // FlutterFire starts Auth with initializeAuth(…, popupRedirectResolver:
    // browserPopupRedirectResolver). On phones and in Safari that resolver loads
    // https://apis.google.com/js/api.js when the app starts. flutter_bootstrap.js wraps the
    // public initializeAuth so that Auth starts without one, the function's documented default.
    // If FlutterFire stops calling initializeAuth this way, the wrapper needs another look.
    final interop = _packageSource(
      'firebase_auth_web',
      'lib/src/interop/auth.dart',
    );
    expect(interop, contains('auth_interop.initializeAuth('));
    expect(
      interop,
      contains(
        'popupRedirectResolver: auth_interop.browserPopupRedirectResolver',
      ),
    );
    final bootstrap = File('web/flutter_bootstrap.js').readAsStringSync();
    expect(
      bootstrap,
      matches(
        RegExp(
          r'window\.firebase_auth = \{\s*\.\.\.auth,\s*'
          r'initializeAuth: \(app, options\) =>\s*'
          r'auth\.initializeAuth\(app, \{ \.\.\.options, '
          r'popupRedirectResolver: undefined \}\),\s*\}',
        ),
      ),
    );
    // Only the public API: nothing of the SDK's internals is touched.
    expect(bootstrap, isNot(contains('_shouldInitProactively')));
  });

  test('the import map sends every module import to the local copy', () {
    final html = File('web/index.html').readAsStringSync();
    final importMap = RegExp(
      r'<script type="importmap">(.*?)</script>',
      dotAll: true,
    ).firstMatch(html);
    expect(importMap, isNotNull, reason: 'web/index.html needs the import map');
    final mapped =
        (json.decode(importMap!.group(1)!) as Map<String, Object?>)['imports']!
            as Map<String, Object?>;
    expect(mapped, <String, String>{
      cdnApp: './firebase/$version/firebase-app.js',
    });

    // What each vendored module imports: firebase-auth.js imports firebase-app.js by its CDN
    // address, and nothing else is imported. A new import would go to the network.
    final specifier = RegExp(
      r'''(?:\bfrom\s*|\bimport\s*\(\s*|\bimport\s*)["']([^"']+)["']''',
    );
    final importsOf = <String, Set<String>>{
      for (final name in modules)
        name: specifier
            .allMatches(File('web/firebase/$version/$name').readAsStringSync())
            .map((match) => match.group(1)!)
            .toSet(),
    };
    expect(importsOf, <String, Set<String>>{
      'firebase-app.js': <String>{},
      'firebase-auth.js': <String>{cdnApp},
    });
  });
}

/// A file of a resolved package (`.dart_tool/package_config.json`).
String _packageSource(String name, String path) {
  final configFile = File('.dart_tool/package_config.json');
  final packages =
      (json.decode(configFile.readAsStringSync())
              as Map<String, Object?>)['packages']!
          as List<Object?>;
  final package = packages.cast<Map<String, Object?>>().singleWhere(
    (entry) => entry['name'] == name,
  );
  var root = package['rootUri']! as String;
  if (!root.endsWith('/')) {
    root = '$root/';
  }
  return File.fromUri(configFile.absolute.uri.resolve(root).resolve(path))
      .readAsStringSync();
}

/// `supportedFirebaseJsSdkVersion` of the resolved firebase_core_web package.
String _supportedFirebaseJsSdkVersion() {
  final source = _packageSource(
    'firebase_core_web',
    'lib/src/firebase_sdk_version.dart',
  );
  final version = RegExp(
    r'''supportedFirebaseJsSdkVersion\s*=\s*['"]([0-9.]+)['"]''',
  ).firstMatch(source);
  if (version == null) {
    throw StateError(
      'supportedFirebaseJsSdkVersion not found in firebase_core_web',
    );
  }
  return version.group(1)!;
}
