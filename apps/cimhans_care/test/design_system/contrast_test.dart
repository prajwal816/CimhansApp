import 'dart:math' as math;

import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Contrast of the colour tokens, computed with the WCAG 2.x formula (`docs/06-ui-spec.md` §3).
///
/// This does not depend on how text is rasterised, unlike `textContrastGuideline`, which samples
/// rendered pixels; the accessibility tests run that guideline as well.
void main() {
  const palettes = <String, CimhansPalette>{
    'light': CimhansPalette.light,
    'dark': CimhansPalette.dark,
  };

  for (final MapEntry(key: name, value: p) in palettes.entries) {
    group('$name palette', () {
      test('text and status colours reach 4.5:1 on pages and surfaces', () {
        final foregrounds = <String, Color>{
          'textPrimary': p.textPrimary,
          'textSecondary': p.textSecondary,
          'error': p.error,
          'success': p.success,
          'warning': p.warning,
          'info': p.info,
        };
        for (final MapEntry(key: token, value: colour) in foregrounds.entries) {
          for (final MapEntry(key: ground, value: backgroundColour)
              in <String, Color>{
                'background': p.background,
                'surface': p.surface,
              }.entries) {
            expect(
              contrastRatio(colour, backgroundColour),
              greaterThanOrEqualTo(4.5),
              reason: '$token on $ground',
            );
          }
        }
      });

      test('text on the brand and on filled buttons reaches 4.5:1', () {
        expect(contrastRatio(p.onBrand, p.brand), greaterThanOrEqualTo(4.5));
        expect(
          contrastRatio(p.onPrimaryAction, p.primaryAction),
          greaterThanOrEqualTo(4.5),
        );
      });

      test('input borders, buttons and the focus outline reach 3:1', () {
        for (final ground in <Color>[p.background, p.surface]) {
          expect(contrastRatio(p.outline, ground), greaterThanOrEqualTo(3));
          expect(
            contrastRatio(p.primaryAction, ground),
            greaterThanOrEqualTo(3),
          );
          expect(contrastRatio(p.textPrimary, ground), greaterThanOrEqualTo(3));
        }
      });
    });
  }

  test('the formula reproduces the reference values of the UI spec', () {
    const white = Color(0xFFFFFFFF);
    expect(contrastRatio(const Color(0xFF000000), white), closeTo(21, 0.01));
    expect(
      contrastRatio(CimhansPalette.light.textSecondary, white),
      closeTo(7.81, 0.01),
    );
    expect(
      contrastRatio(
        CimhansPalette.light.warning,
        CimhansPalette.light.background,
      ),
      closeTo(4.52, 0.01),
    );
  });
}

/// WCAG 2.x contrast ratio of two opaque sRGB colours.
double contrastRatio(Color a, Color b) {
  final first = _relativeLuminance(a);
  final second = _relativeLuminance(b);
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
}

double _relativeLuminance(Color colour) {
  double linear(double channel) => channel <= 0.04045
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * linear(colour.r) +
      0.7152 * linear(colour.g) +
      0.0722 * linear(colour.b);
}
