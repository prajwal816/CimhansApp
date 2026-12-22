import 'package:material_ui/material_ui.dart';

/// Colour tokens from `docs/06-ui-spec.md` §3, light and dark.
///
/// Widgets read them from the theme with [CimhansPalette.of]; hex values appear only in this
/// folder (a test enforces it).
@immutable
final class CimhansPalette extends ThemeExtension<CimhansPalette> {
  const CimhansPalette({
    required this.brand,
    required this.background,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.onBrand,
    required this.primaryAction,
    required this.onPrimaryAction,
    required this.outline,
    required this.divider,
    required this.error,
    required this.success,
    required this.warning,
    required this.info,
  });

  static const CimhansPalette light = CimhansPalette(
    brand: Color(0xFF000000),
    background: Color(0xFFF5F5F5),
    surface: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF171717),
    textSecondary: Color(0xFF525252),
    onBrand: Color(0xFFFFFFFF),
    primaryAction: Color(0xFF171717),
    onPrimaryAction: Color(0xFFFFFFFF),
    outline: Color(0xFF737373),
    divider: Color(0xFFD4D4D4),
    error: Color(0xFFB91C1C),
    success: Color(0xFF15803D),
    warning: Color(0xFFA16207),
    info: Color(0xFF1D4ED8),
  );

  static const CimhansPalette dark = CimhansPalette(
    brand: Color(0xFF000000),
    background: Color(0xFF000000),
    surface: Color(0xFF171717),
    textPrimary: Color(0xFFF5F5F5),
    textSecondary: Color(0xFFA3A3A3),
    onBrand: Color(0xFFFFFFFF),
    primaryAction: Color(0xFFF5F5F5),
    onPrimaryAction: Color(0xFF171717),
    outline: Color(0xFF737373),
    divider: Color(0xFF404040),
    error: Color(0xFFF87171),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    info: Color(0xFF60A5FA),
  );

  /// App bar, splash and logo background.
  final Color brand;

  /// Page background.
  final Color background;

  /// Cards, sheets, dialogs and inputs.
  final Color surface;

  /// Body text and headings.
  final Color textPrimary;

  /// Supporting text and captions.
  final Color textSecondary;

  /// Text and icons on [brand].
  final Color onBrand;

  /// Filled buttons.
  final Color primaryAction;

  /// Text on [primaryAction].
  final Color onPrimaryAction;

  /// Input borders and other boundaries that must stay visible (never body text).
  final Color outline;

  /// Decorative separators only: too low in contrast to carry meaning.
  final Color divider;

  /// Errors, always with an icon and text.
  final Color error;

  /// Completed or confirmed, always with an icon and text.
  final Color success;

  /// Pending or needs attention, always with an icon and text.
  final Color warning;

  /// Links and informational notices.
  final Color info;

  /// The palette of the current theme.
  static CimhansPalette of(BuildContext context) =>
      Theme.of(context).extension<CimhansPalette>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  /// Every token with its name, for the design gallery.
  Map<String, Color> get entries => <String, Color>{
    'brand': brand,
    'background': background,
    'surface': surface,
    'textPrimary': textPrimary,
    'textSecondary': textSecondary,
    'onBrand': onBrand,
    'primaryAction': primaryAction,
    'onPrimaryAction': onPrimaryAction,
    'outline': outline,
    'divider': divider,
    'error': error,
    'success': success,
    'warning': warning,
    'info': info,
  };

  @override
  CimhansPalette copyWith({
    Color? brand,
    Color? background,
    Color? surface,
    Color? textPrimary,
    Color? textSecondary,
    Color? onBrand,
    Color? primaryAction,
    Color? onPrimaryAction,
    Color? outline,
    Color? divider,
    Color? error,
    Color? success,
    Color? warning,
    Color? info,
  }) => CimhansPalette(
    brand: brand ?? this.brand,
    background: background ?? this.background,
    surface: surface ?? this.surface,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    onBrand: onBrand ?? this.onBrand,
    primaryAction: primaryAction ?? this.primaryAction,
    onPrimaryAction: onPrimaryAction ?? this.onPrimaryAction,
    outline: outline ?? this.outline,
    divider: divider ?? this.divider,
    error: error ?? this.error,
    success: success ?? this.success,
    warning: warning ?? this.warning,
    info: info ?? this.info,
  );

  @override
  CimhansPalette lerp(CimhansPalette? other, double t) {
    if (other == null) {
      return this;
    }
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return CimhansPalette(
      brand: mix(brand, other.brand),
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      onBrand: mix(onBrand, other.onBrand),
      primaryAction: mix(primaryAction, other.primaryAction),
      onPrimaryAction: mix(onPrimaryAction, other.onPrimaryAction),
      outline: mix(outline, other.outline),
      divider: mix(divider, other.divider),
      error: mix(error, other.error),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      info: mix(info, other.info),
    );
  }
}

/// Spacing on the 4 dp grid (`06-ui-spec.md` §4).
abstract final class CimhansSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  /// Page padding: 16 on phones, 24 from 600 dp.
  static double pagePaddingFor(double width) =>
      width < CimhansBreakpoints.medium ? md : lg;

  static EdgeInsets pagePadding(BuildContext context) =>
      EdgeInsets.all(pagePaddingFor(MediaQuery.sizeOf(context).width));
}

/// Corner radii (`06-ui-spec.md` §4). Chips are fully rounded ([StadiumBorder]).
abstract final class CimhansRadius {
  static const double card = 12;
  static const double dialog = 12;
  static const double input = 8;
  static const double button = 8;
}

/// Layout breakpoints in dp (`06-ui-spec.md` §5).
abstract final class CimhansBreakpoints {
  /// From here: navigation rail instead of the bottom bar.
  static const double medium = 600;

  /// From here: extended navigation rail.
  static const double expanded = 840;

  /// From here: permanent side navigation and centred content.
  static const double large = 1200;

  /// Maximum width of page content on wide screens.
  static const double maxContentWidth = 1200;
}

/// Sizes that are part of the accessibility rules (`06-ui-spec.md` §4 and §8).
abstract final class CimhansSizes {
  /// Minimum touch target in both directions.
  static const double minTouchTarget = 48;

  /// Width of the visible focus outline.
  static const double focusOutline = 2;

  /// Icon size inside status chips and inline messages.
  static const double inlineIcon = 18;

  /// Height of the logo in app bars.
  static const double appBarLogoHeight = 28;

  /// Navigation labels stop growing at this text scale (Material's navigation bar does the
  /// same); page content still scales to 200 %.
  static const double maxNavigationTextScale = 1.3;
}

/// Type scale from `06-ui-spec.md` §4 (Material 3 roles, sizes in logical pixels / sp).
abstract final class CimhansType {
  static const String fontFamily = 'NotoSans';
  static const List<String> fontFamilyFallback = <String>[
    'NotoSansTelugu',
    'NotoSansDevanagari',
  ];

  static const double headlineMedium = 28;
  static const double titleLarge = 22;
  static const double titleMedium = 16;
  static const double bodyLarge = 16;
  static const double bodyMedium = 14;
  static const double labelLarge = 14;
  static const double labelMedium = 12;
}
