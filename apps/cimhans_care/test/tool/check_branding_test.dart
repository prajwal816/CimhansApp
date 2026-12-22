import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_branding.dart';

/// The checker is tested with temporary dummy files only: no artwork exists in the repository.
void main() {
  late Directory root;
  late Directory sourceDir;
  late Directory appDir;

  final dummyPng = <int>[137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 0];
  const dummySvg = '<svg xmlns="http://www.w3.org/2000/svg"></svg>';

  setUp(() {
    root = Directory.systemTemp.createTempSync('cimhans-branding-test-');
    sourceDir = Directory('${root.path}/assets/branding')
      ..createSync(recursive: true);
    appDir = Directory('${root.path}/app/assets/branding')
      ..createSync(recursive: true);
  });

  tearDown(() => root.deleteSync(recursive: true));

  void writeSources() {
    for (final name in requiredSourceFiles) {
      final file = File('${sourceDir.path}/$name');
      if (name.endsWith('.png')) {
        file.writeAsBytesSync(dummyPng);
      } else {
        file.writeAsStringSync(dummySvg);
      }
    }
  }

  void copyToApp() {
    for (final name in requiredAppFiles) {
      File('${sourceDir.path}/$name').copySync('${appDir.path}/$name');
    }
  }

  test('fails and names every file while nothing has been supplied', () {
    final problems = checkBranding(sourceDir: sourceDir, appDir: appDir);
    expect(
      problems,
      hasLength(requiredSourceFiles.length + requiredAppFiles.length),
    );
    for (final name in requiredSourceFiles) {
      expect(
        problems.any((problem) => problem.contains(name)),
        isTrue,
        reason: name,
      );
    }
  });

  test('fails while the app has no copies', () {
    writeSources();
    final problems = checkBranding(sourceDir: sourceDir, appDir: appDir);
    expect(problems, hasLength(requiredAppFiles.length));
    expect(
      problems.every((problem) => problem.contains('copy it unchanged')),
      isTrue,
    );
  });

  test(
    'passes when the files are present and the app bundles identical copies',
    () {
      writeSources();
      copyToApp();
      expect(checkBranding(sourceDir: sourceDir, appDir: appDir), isEmpty);
    },
  );

  test('fails when a bundled copy differs from the supplied file', () {
    writeSources();
    copyToApp();
    File('${appDir.path}/${requiredAppFiles.first}')
        .writeAsBytesSync(<int>[...dummyPng, 1]);
    final problems = checkBranding(sourceDir: sourceDir, appDir: appDir);
    expect(problems.single, contains('differs from'));
  });

  test('fails for files that are not PNG or SVG', () {
    writeSources();
    copyToApp();
    File('${sourceDir.path}/cimhans-logo.svg')
        .writeAsStringSync('not an image');
    File('${sourceDir.path}/cimhans-symbol-1024.png')
        .writeAsStringSync('not a png');
    final problems = checkBranding(sourceDir: sourceDir, appDir: appDir);
    expect(problems, contains(contains('cimhans-logo.svg is not an SVG file')));
    expect(
      problems,
      contains(contains('cimhans-symbol-1024.png is not a PNG file')),
    );
  });

  test(
    'the real repository has no logo artwork yet, so the check fails (D1)',
    () {
      final problems = checkBranding(
        sourceDir: Directory('../../assets/branding'),
        appDir: Directory('assets/branding'),
      );
      expect(
        problems,
        isNotEmpty,
        reason:
            'When CIMHANS has supplied the official files, delete this test and update '
            'docs/08-milestones.md (B6) and assets/branding/README.md.',
      );
    },
  );
}
