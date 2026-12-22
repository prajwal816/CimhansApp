import 'package:cimhans_care/core/design_system/tokens.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Light and dark Material 3 themes built only from the tokens in `tokens.dart`.
abstract final class CimhansTheme {
  static final ThemeData light = _build(CimhansPalette.light, Brightness.light);
  static final ThemeData dark = _build(CimhansPalette.dark, Brightness.dark);

  static const Color _transparent = Color(0x00000000);

  static ThemeData _build(CimhansPalette p, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.primaryAction,
      onPrimary: p.onPrimaryAction,
      primaryContainer: p.primaryAction,
      onPrimaryContainer: p.onPrimaryAction,
      secondary: p.textSecondary,
      onSecondary: p.surface,
      secondaryContainer: p.divider,
      onSecondaryContainer: p.textPrimary,
      tertiary: p.info,
      onTertiary: p.surface,
      tertiaryContainer: p.surface,
      onTertiaryContainer: p.info,
      error: p.error,
      onError: p.surface,
      errorContainer: p.surface,
      onErrorContainer: p.error,
      surface: p.surface,
      onSurface: p.textPrimary,
      onSurfaceVariant: p.textSecondary,
      surfaceDim: p.background,
      surfaceBright: p.surface,
      surfaceContainerLowest: p.surface,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surface,
      surfaceContainerHighest: p.surface,
      outline: p.outline,
      outlineVariant: p.divider,
      shadow: p.brand,
      scrim: p.brand,
      inverseSurface: p.textPrimary,
      onInverseSurface: p.surface,
      inversePrimary: p.surface,
      surfaceTint: _transparent,
    );

    const buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(CimhansRadius.button)),
    );
    const minButtonSize = Size(64, CimhansSizes.minTouchTarget);
    const inputRadius = BorderRadius.all(Radius.circular(CimhansRadius.input));

    // Visible focus: a 2 dp outline in the text colour. Filled buttons already use that colour
    // as their fill, so their outline uses the button's own text colour instead.
    WidgetStateProperty<BorderSide?> focusOutline(
      Color color, {
      BorderSide? otherwise,
    }) => WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: color, width: CimhansSizes.focusOutline)
          : otherwise,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.surface,
      fontFamily: CimhansType.fontFamily,
      fontFamilyFallback: CimhansType.fontFamilyFallback,
      // Material defaults for desktop shrink touch targets; keep 48 dp everywhere, including
      // the web on desktop computers.
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      extensions: <ThemeExtension<dynamic>>[p],
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: CimhansType.headlineMedium,
          height: 36 / 28,
        ),
        titleLarge: TextStyle(
          fontSize: CimhansType.titleLarge,
          height: 28 / 22,
        ),
        titleMedium: TextStyle(
          fontSize: CimhansType.titleMedium,
          height: 24 / 16,
          fontWeight: FontWeight.w500,
        ),
        bodyLarge: TextStyle(fontSize: CimhansType.bodyLarge, height: 1.5),
        bodyMedium: TextStyle(
          fontSize: CimhansType.bodyMedium,
          height: 20 / 14,
        ),
        labelLarge: TextStyle(
          fontSize: CimhansType.labelLarge,
          height: 20 / 14,
          fontWeight: FontWeight.w500,
        ),
        labelMedium: TextStyle(
          fontSize: CimhansType.labelMedium,
          height: 16 / 12,
        ),
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: p.brand,
        foregroundColor: p.onBrand,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: _transparent,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: _transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(CimhansRadius.card),
          ),
          side: BorderSide(color: p.divider),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: _transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(CimhansRadius.dialog)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primaryAction,
          foregroundColor: p.onPrimaryAction,
          minimumSize: minButtonSize,
          shape: buttonShape,
        ).copyWith(side: focusOutline(p.onPrimaryAction)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style:
            OutlinedButton.styleFrom(
              foregroundColor: p.textPrimary,
              minimumSize: minButtonSize,
              shape: buttonShape,
            ).copyWith(
              side: focusOutline(
                p.textPrimary,
                otherwise: BorderSide(color: p.outline),
              ),
            ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.textPrimary,
          minimumSize: minButtonSize,
          shape: buttonShape,
        ).copyWith(side: focusOutline(p.textPrimary)),
      ),
      dividerTheme: DividerThemeData(color: p.divider, thickness: 1, space: 1),
      listTileTheme: ListTileThemeData(
        iconColor: p.textSecondary,
        textColor: p.textPrimary,
        minTileHeight: 56,
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: _transparent,
        elevation: 0,
        shape: const RoundedRectangleBorder(),
      ),
    );

    // Component text styles are derived from the final text theme so that they carry the font
    // family and its Telugu and Devanagari fallbacks. `ThemeData.fontFamily` reaches only the
    // text themes, and some components (navigation rail and drawer, snack bar) replace the
    // surrounding text style with theirs instead of merging it, so a bare `TextStyle` there
    // would fall back to the platform font.
    final text = base.textTheme;
    WidgetStateProperty<TextStyle> navigationLabel(TextStyle style) =>
        WidgetStateProperty.resolveWith(
          (states) => style.copyWith(
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? p.textPrimary
                : p.textSecondary,
          ),
        );
    WidgetStateProperty<IconThemeData> navigationIcon() =>
        WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? p.textPrimary
                : p.textSecondary,
          ),
        );
    final railLabel = navigationLabel(text.labelMedium!);

    return base.copyWith(
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: p.surface,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: text.bodyLarge!.copyWith(color: p.textPrimary),
        floatingLabelStyle: text.bodyLarge!.copyWith(color: p.textPrimary),
        helperStyle: text.bodyMedium!.copyWith(color: p.textSecondary),
        errorStyle: text.bodyMedium!.copyWith(color: p.error),
        // Never cut: at 200 % text on a phone, a field's instructions take several lines
        // (docs/06-ui-spec.md §8). Flutter needs a number; null would mean one line.
        helperMaxLines: 12,
        errorMaxLines: 12,
        border: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: p.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: p.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(
            color: p.textPrimary,
            width: CimhansSizes.focusOutline,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: p.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(
            color: p.error,
            width: CimhansSizes.focusOutline,
          ),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: inputRadius,
          borderSide: BorderSide(color: p.divider),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: p.outline),
        backgroundColor: p.surface,
        labelStyle: text.labelLarge!.copyWith(color: p.textPrimary),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: _transparent,
        indicatorColor: p.divider,
        elevation: 0,
        labelTextStyle: navigationLabel(text.labelMedium!),
        iconTheme: navigationIcon(),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.divider,
        selectedIconTheme: IconThemeData(color: p.textPrimary),
        unselectedIconTheme: IconThemeData(color: p.textSecondary),
        selectedLabelTextStyle: railLabel.resolve(const <WidgetState>{
          WidgetState.selected,
        }),
        unselectedLabelTextStyle: railLabel.resolve(const <WidgetState>{}),
      ),
      navigationDrawerTheme: NavigationDrawerThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: _transparent,
        indicatorColor: p.divider,
        elevation: 0,
        labelTextStyle: navigationLabel(text.labelLarge!),
        iconTheme: navigationIcon(),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.textPrimary,
        contentTextStyle: text.bodyMedium!.copyWith(color: p.surface),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
