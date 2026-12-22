// Fails when the official CIMHANS logo files are missing (decision D1).
//
// Release builds run this first (tool/build_release.sh, tool/build_release.ps1), so the app can
// never be released without the real logo. It only checks that the files exist, are real PNG/SVG
// files and that the app bundles exactly the files from /assets/branding; it never creates,
// draws or downloads artwork.
//
// Usage (from apps/cimhans_care): dart run tool/check_branding.dart
import 'dart:io';

/// The files CIMHANS supplies, as listed in /assets/branding/README.md.
const List<String> requiredSourceFiles = <String>[
  'cimhans-logo.svg',
  'cimhans-logo-1024.png',
  'cimhans-symbol.svg',
  'cimhans-symbol-1024.png',
];

/// The files the app bundles (apps/cimhans_care/assets/branding/), copied unchanged from the
/// source folder.
const List<String> requiredAppFiles = <String>[
  'cimhans-logo-1024.png',
  'cimhans-symbol-1024.png',
];

const List<int> _pngSignature = <int>[137, 80, 78, 71, 13, 10, 26, 10];

/// Returns the problems found; an empty list means the official files are in place.
List<String> checkBranding({
  required Directory sourceDir,
  required Directory appDir,
}) {
  final problems = <String>[];
  for (final name in requiredSourceFiles) {
    final file = File('${sourceDir.path}/$name');
    if (!file.existsSync()) {
      problems.add('missing ${_display(file)}');
      continue;
    }
    final bytes = file.readAsBytesSync();
    if (name.endsWith('.png') && !_startsWith(bytes, _pngSignature)) {
      problems.add('${_display(file)} is not a PNG file');
    }
    if (name.endsWith('.svg') &&
        !String.fromCharCodes(bytes.take(4096)).contains('<svg')) {
      problems.add('${_display(file)} is not an SVG file');
    }
  }
  for (final name in requiredAppFiles) {
    final copy = File('${appDir.path}/$name');
    final source = File('${sourceDir.path}/$name');
    if (!copy.existsSync()) {
      problems.add(
        'missing ${_display(copy)} (copy it unchanged from ${_display(source)})',
      );
    } else if (source.existsSync() &&
        !_sameBytes(copy.readAsBytesSync(), source.readAsBytesSync())) {
      problems.add('${_display(copy)} differs from ${_display(source)}');
    }
  }
  return problems;
}

bool _startsWith(List<int> bytes, List<int> prefix) {
  if (bytes.length < prefix.length) {
    return false;
  }
  for (var i = 0; i < prefix.length; i++) {
    if (bytes[i] != prefix[i]) {
      return false;
    }
  }
  return true;
}

bool _sameBytes(List<int> a, List<int> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

String _display(File file) => file.path.replaceAll(r'\', '/');

void main(List<String> arguments) {
  // Run from apps/cimhans_care: the logo sources live in the repository's /assets/branding.
  final problems = checkBranding(
    sourceDir: Directory('../../assets/branding'),
    appDir: Directory('assets/branding'),
  );
  if (problems.isEmpty) {
    stdout.writeln(
      'Branding check passed: the official CIMHANS logo files are present.',
    );
    return;
  }
  stderr
    ..writeln(
      'Branding check FAILED: the official CIMHANS logo files are missing or invalid.',
    )
    ..writeln(
      'A release build is not possible until CIMHANS supplies them (decision D1 in',
    )
    ..writeln(
      'docs/00-plan-review.md; see assets/branding/README.md). Never substitute other',
    )
    ..writeln('artwork.')
    ..writeln();
  for (final problem in problems) {
    stderr.writeln('  - $problem');
  }
  exitCode = 1;
}
