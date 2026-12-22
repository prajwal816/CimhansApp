@Tags(<String>['golden'])
library;

import 'package:cimhans_care/features/dev/component_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

/// Every design-system component, light and dark, at text scale 1.0 and 2.0, on a phone-width
/// and a desktop-width page.
///
/// The window is much taller than the catalogue so that all of it is painted; the image is
/// cropped to the catalogue itself, so it needs no hand-tuned height when components are added.
const double _windowHeight = 10000;
const Key _catalogKey = ValueKey<String>('catalog');

void main() {
  for (final width in <double>[360, 1024]) {
    for (final brightness in Brightness.values) {
      for (final textScale in <double>[1, 2]) {
        final name =
            'components_w${width.toInt()}_${brightness.name}_x${textScale.toInt()}';
        testWidgets(name, (tester) async {
          setWindowSize(tester, Size(width, _windowHeight));
          await pumpThemed(
            tester,
            Scaffold(
              body: SingleChildScrollView(
                child: RepaintBoundary(
                  key: _catalogKey,
                  child: Builder(
                    builder: (context) => Material(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      child: const Padding(
                        padding: EdgeInsets.all(16),
                        child: ComponentCatalog(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            brightness: brightness,
            textScale: textScale,
          );
          expect(
            tester.getSize(find.byKey(_catalogKey)).height,
            lessThan(_windowHeight),
            reason: 'the whole catalogue must be on screen to be painted',
          );
          await expectLater(
            find.byKey(_catalogKey),
            matchesGoldenFile('goldens/components/$name.png'),
          );
        });
      }
    }
  }
}
