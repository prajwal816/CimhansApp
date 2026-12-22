import 'package:cimhans_care/core/branding/brand_assets.dart';
import 'package:cimhans_care/core/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

void main() {
  group('BrandLogo', () {
    testWidgets(
      'shows the text "CIMHANS Care" while the logo files are missing',
      (tester) async {
        await pumpThemed(tester, const BrandLogo());
        expect(find.text('CIMHANS Care'), findsOneWidget);
        expect(find.byType(Image), findsNothing);
      },
    );

    testWidgets('shows the official file, named "CIMHANS", once bundled', (
      tester,
    ) async {
      await pumpThemed(tester, const BrandLogo(), brandAssetsAvailable: true);
      final image = tester.widget<Image>(find.byType(Image));
      expect(image.semanticLabel, 'CIMHANS');
      expect((image.image as AssetImage).assetName, BrandAssets.logo);
    });

    testWidgets(
      'falls back to the text when the image cannot be loaded, never to other artwork',
      (tester) async {
        // The test bundle has no logo file, so loading it fails, as it would with a damaged file.
        await pumpThemed(tester, const BrandLogo(), brandAssetsAvailable: true);
        expect(find.text('CIMHANS Care'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('StatusChip', () {
    testWidgets(
      'shows the label, an icon and the tone colour, never colour alone',
      (tester) async {
        await pumpThemed(
          tester,
          const Scaffold(
            body: StatusChip(label: 'Submitted', tone: StatusTone.info),
          ),
        );
        expect(find.text('Submitted'), findsOneWidget);
        final icon = tester.widget<Icon>(find.byType(Icon));
        expect(icon.icon, StatusTone.info.icon);
        expect(icon.color, CimhansPalette.light.info);
      },
    );

    testWidgets('every tone has its own icon and colour', (tester) async {
      expect(
        StatusTone.values.map((tone) => tone.icon).toSet(),
        hasLength(StatusTone.values.length),
      );
      for (final palette in <CimhansPalette>[
        CimhansPalette.light,
        CimhansPalette.dark,
      ]) {
        expect(
          StatusTone.values.map((tone) => tone.colorIn(palette)).toSet(),
          hasLength(StatusTone.values.length),
        );
      }
    });
  });

  group('LabeledTextField', () {
    testWidgets('shows its label and helper text', (tester) async {
      await pumpThemed(
        tester,
        const Scaffold(
          body: LabeledTextField(label: 'Sample field', helperText: 'Helper'),
        ),
      );
      expect(find.text('Sample field'), findsOneWidget);
      expect(find.text('Helper'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsNothing);
    });

    testWidgets('shows an error as text plus an icon', (tester) async {
      await pumpThemed(
        tester,
        const Scaffold(
          body: LabeledTextField(label: 'Sample field', errorText: 'Required.'),
        ),
      );
      expect(find.text('Required.'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsOneWidget);
    });

    testWidgets('the label is the accessible name of the field', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpThemed(
        tester,
        const Scaffold(body: LabeledTextField(label: 'Sample field')),
      );
      // getSemantics walks up from the widget's outermost render object, which for a
      // TextField is above its own semantics node; find the node by its label instead.
      expect(
        tester.getSemantics(find.bySemanticsLabel('Sample field')),
        isSemantics(
          label: 'Sample field',
          isTextField: true,
          hasTapAction: true,
          isFocusable: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      handle.dispose();
    });
  });

  group('states', () {
    testWidgets('EmptyState shows its sentence and optional action', (
      tester,
    ) async {
      var tapped = false;
      await pumpThemed(
        tester,
        Scaffold(
          body: EmptyState(
            message: 'Nothing here yet.',
            actionLabel: 'Refresh',
            onAction: () => tapped = true,
          ),
        ),
      );
      expect(find.text('Nothing here yet.'), findsOneWidget);
      await tester.tap(find.text('Refresh'));
      expect(tapped, isTrue);
    });

    testWidgets(
      'ErrorState shows the title, a retry button and the reference',
      (tester) async {
        var retried = 0;
        await pumpThemed(
          tester,
          Scaffold(
            body: ErrorState(
              title: 'The service is not available right now.',
              requestId: 'req-1',
              onRetry: () => retried++,
            ),
          ),
        );
        expect(
          find.text('The service is not available right now.'),
          findsOneWidget,
        );
        expect(find.text('Reference: req-1'), findsOneWidget);
        await tester.tap(find.text('Try again'));
        expect(retried, 1);
      },
    );

    testWidgets('ErrorState without a request id shows no reference', (
      tester,
    ) async {
      await pumpThemed(
        tester,
        const Scaffold(body: ErrorState(title: 'Failed.')),
      );
      expect(find.textContaining('Reference'), findsNothing);
      expect(find.text('Try again'), findsNothing);
    });

    testWidgets('NotFoundState never says whether the record exists', (
      tester,
    ) async {
      await pumpThemed(tester, Scaffold(body: NotFoundState(onAction: () {})));
      expect(find.text("We couldn't find this."), findsOneWidget);
      expect(find.text('Go to the start'), findsOneWidget);
    });

    testWidgets('OfflineBanner explains that changes are paused', (
      tester,
    ) async {
      await pumpThemed(tester, const Scaffold(body: OfflineBanner()));
      expect(find.textContaining("You're offline."), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);
    });

    testWidgets('LoadingSkeleton is announced as loading', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpThemed(tester, const Scaffold(body: LoadingSkeleton()));
      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      handle.dispose();
    });
  });

  group('confirmation dialog', () {
    Future<bool?> open(WidgetTester tester, String button) async {
      bool? result;
      await pumpThemed(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await showConfirmationDialog(
                context,
                title: 'Sign this note?',
                message: 'Signing makes this note permanent.',
                confirmLabel: 'Sign',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Signing makes this note permanent.'), findsOneWidget);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      return result;
    }

    testWidgets('confirming completes with true', (tester) async {
      expect(await open(tester, 'Sign'), isTrue);
    });

    testWidgets('cancelling completes with false', (tester) async {
      expect(await open(tester, 'Cancel'), isFalse);
    });
  });

  group('themes', () {
    test('use the colour tokens of docs/06-ui-spec.md §3', () {
      expect(
        CimhansTheme.light.scaffoldBackgroundColor,
        CimhansPalette.light.background,
      );
      expect(
        CimhansTheme.dark.scaffoldBackgroundColor,
        CimhansPalette.dark.background,
      );
      expect(
        CimhansTheme.light.colorScheme.surface,
        CimhansPalette.light.surface,
      );
      expect(
        CimhansTheme.dark.colorScheme.surface,
        CimhansPalette.dark.surface,
      );
      expect(
        CimhansTheme.light.colorScheme.onSurface,
        CimhansPalette.light.textPrimary,
      );
      expect(CimhansTheme.light.colorScheme.error, CimhansPalette.light.error);
      expect(CimhansTheme.dark.colorScheme.error, CimhansPalette.dark.error);
      expect(
        CimhansTheme.light.extension<CimhansPalette>(),
        CimhansPalette.light,
      );
      expect(
        CimhansTheme.dark.extension<CimhansPalette>(),
        CimhansPalette.dark,
      );
    });

    test('app bars are brand black with white content in both themes', () {
      for (final theme in <ThemeData>[CimhansTheme.light, CimhansTheme.dark]) {
        final appBar = theme.appBarTheme;
        expect(appBar.backgroundColor, CimhansPalette.light.brand);
        expect(appBar.foregroundColor, CimhansPalette.light.onBrand);
      }
    });

    test('use the type scale of docs/06-ui-spec.md §4 with Noto Sans', () {
      final text = CimhansTheme.light.textTheme;
      expect(text.headlineMedium?.fontSize, 28);
      expect(text.titleLarge?.fontSize, 22);
      expect(text.titleMedium?.fontSize, 16);
      expect(text.titleMedium?.fontWeight, FontWeight.w500);
      expect(text.bodyLarge?.fontSize, 16);
      expect(text.bodyMedium?.fontSize, 14);
      expect(text.labelLarge?.fontSize, 14);
      expect(text.labelLarge?.fontWeight, FontWeight.w500);
      expect(text.labelMedium?.fontSize, 12);
      expect(text.bodyLarge!.height, greaterThanOrEqualTo(1.4));
      expect(text.bodyMedium!.height, greaterThanOrEqualTo(1.4));
      expect(text.bodyLarge?.fontFamily, 'NotoSans');
    });

    test('every component text style uses Noto Sans and its fallbacks', () {
      // Components such as the navigation rail replace the surrounding text style with their
      // own, so a style without a family would show the platform font.
      const selected = <WidgetState>{WidgetState.selected};
      const unselected = <WidgetState>{};
      for (final theme in <ThemeData>[CimhansTheme.light, CimhansTheme.dark]) {
        final styles = <String, TextStyle?>{
          'navigation bar': theme.navigationBarTheme.labelTextStyle?.resolve(
            unselected,
          ),
          'navigation bar, selected': theme.navigationBarTheme.labelTextStyle
              ?.resolve(selected),
          'navigation rail': theme.navigationRailTheme.unselectedLabelTextStyle,
          'navigation rail, selected':
              theme.navigationRailTheme.selectedLabelTextStyle,
          'navigation drawer': theme.navigationDrawerTheme.labelTextStyle
              ?.resolve(unselected),
          'navigation drawer, selected': theme
              .navigationDrawerTheme
              .labelTextStyle
              ?.resolve(selected),
          'chip': theme.chipTheme.labelStyle,
          'input label': theme.inputDecorationTheme.labelStyle,
          'input floating label': theme.inputDecorationTheme.floatingLabelStyle,
          'input helper': theme.inputDecorationTheme.helperStyle,
          'input error': theme.inputDecorationTheme.errorStyle,
          'snack bar': theme.snackBarTheme.contentTextStyle,
          'headlineMedium': theme.textTheme.headlineMedium,
          'bodyLarge': theme.textTheme.bodyLarge,
          'labelMedium': theme.textTheme.labelMedium,
        };
        for (final MapEntry(key: name, value: style) in styles.entries) {
          expect(style?.fontFamily, CimhansType.fontFamily, reason: name);
          expect(
            style?.fontFamilyFallback,
            CimhansType.fontFamilyFallback,
            reason: name,
          );
        }
      }
    });

    test('keep 48 dp touch targets on every platform', () {
      for (final theme in <ThemeData>[CimhansTheme.light, CimhansTheme.dark]) {
        expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
        expect(theme.visualDensity, VisualDensity.standard);
        final minimum = theme.filledButtonTheme.style?.minimumSize?.resolve(
          <WidgetState>{},
        );
        expect(minimum?.height, CimhansSizes.minTouchTarget);
      }
    });
  });
}
