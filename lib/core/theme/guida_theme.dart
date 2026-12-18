import 'package:material_ui/material_ui.dart';

/// Colours from docs/design.md that Material's colour scheme has no place for.
class const GuidaColors({
  required final Color brand,
  required final Color walked,
  required final Color link,
  required final Color tint,
  required final Color panel,
  required final Color muted,
  required final Color line,
  required final Color fieldLine,
  required final Color land,
  required final Color campus,
  required final Color building,
  required final Color road,
  required final Color water,
  required final Color pitch,
}) extends ThemeExtension<GuidaColors> {
  static const light = GuidaColors(
    brand: Color(0xFFFF4F39),
    walked: Color(0xFFFFB9AE),
    link: Color(0xFFB52510),
    tint: Color(0xFFFFE6E1),
    panel: Color(0xFFF1F0EF),
    muted: Color(0xFF5C5855),
    line: Color(0xFFDAD7D4),
    fieldLine: Color(0xFF85807C),
    land: Color(0xFFE8E6E2),
    campus: Color(0xFFF4F2EF),
    building: Color(0xFFCBC5BE),
    road: Color(0xFFFFFFFF),
    water: Color(0xFFBFD9E4),
    pitch: Color(0xFFC9DDBD),
  );

  static const dark = GuidaColors(
    brand: Color(0xFFD63B26),
    walked: Color(0xFFF08A7A),
    link: Color(0xFFFF8A79),
    tint: Color(0xFF4A1F18),
    panel: Color(0xFF242120),
    muted: Color(0xFFB9B2AE),
    line: Color(0xFF3D3836),
    fieldLine: Color(0xFF8C8480),
    land: Color(0xFF2A2725),
    campus: Color(0xFF33302D),
    building: Color(0xFF57504B),
    road: Color(0xFF6E6660),
    water: Color(0xFF1D3440),
    pitch: Color(0xFF36472F),
  );

  static const darkInk = Color(0xFF1C1B1A);

  @override
  GuidaColors copyWith() => this;

  @override
  GuidaColors lerp(GuidaColors? other, double t) =>
      t < 0.5 ? this : other ?? this;
}

extension GuidaThemeContext on BuildContext {
  GuidaColors get colors => Theme.of(this).extension<GuidaColors>()!;
  ColorScheme get scheme => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
}

abstract final class GuidaTheme {
  static final light = _build(
    colors: GuidaColors.light,
    scheme: const ColorScheme.light(
      primary: Color(0xFFC42A14),
      onPrimary: Colors.white,
      secondary: Color(0xFFC42A14),
      onSecondary: Colors.white,
      surface: Colors.white,
      onSurface: GuidaColors.darkInk,
      inverseSurface: GuidaColors.darkInk,
      onInverseSurface: Colors.white,
      inversePrimary: Color(0xFFFF8A79),
    ),
  );

  static final dark = _build(
    colors: GuidaColors.dark,
    scheme: const ColorScheme.dark(
      primary: Color(0xFFFF6B57),
      onPrimary: Color(0xFF1C0B08),
      secondary: Color(0xFFFF6B57),
      onSecondary: Color(0xFF1C0B08),
      surface: Color(0xFF171514),
      onSurface: Color(0xFFF6F2F0),
      inverseSurface: Color(0xFFF6F2F0),
      onInverseSurface: Color(0xFF171514),
      inversePrimary: Color(0xFFB52510),
    ),
  );

  static ThemeData _build({
    required GuidaColors colors,
    required ColorScheme scheme,
  }) {
    TextStyle style(double size, int weight, {double height = 1.2}) =>
        TextStyle(
          fontFamily: 'Overpass',
          fontSize: size,
          fontWeight: FontWeight(weight),
          height: height,
          letterSpacing: size >= 24 ? size * -0.02 : 0,
          color: scheme.onSurface,
        );
    final button = style(18, 700);
    final rounded = RoundedRectangleBorder(borderRadius: .circular(16));

    return ThemeData(
      colorScheme: scheme,
      extensions: [colors],
      scaffoldBackgroundColor: scheme.surface,
      fontFamily: 'Overpass',
      splashFactory: InkSparkle.splashFactory,
      textTheme: TextTheme(
        displaySmall: style(38, 800, height: 1.05),
        headlineLarge: style(32, 800, height: 1.12),
        headlineMedium: style(28, 700, height: 1.15),
        headlineSmall: style(24, 800),
        titleLarge: style(21, 700),
        titleMedium: style(17, 600, height: 1.25),
        bodyLarge: style(17, 400, height: 1.4),
        bodyMedium: style(17, 400, height: 1.4),
        bodySmall: style(15, 400, height: 1.35).copyWith(color: colors.muted),
        labelLarge: button,
        labelMedium: style(14, 600),
      ),
      dividerTheme: DividerThemeData(
        color: colors.line,
        space: 1,
        thickness: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 56),
          padding: const .symmetric(horizontal: 20, vertical: 12),
          textStyle: button,
          shape: rounded,
          disabledBackgroundColor: colors.panel,
          disabledForegroundColor: colors.muted,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.link,
          minimumSize: const Size(48, 48),
          textStyle: style(17, 700),
          shape: rounded,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: colors.tint,
        elevation: 0,
        iconTheme: .resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? colors.link
                : colors.muted,
          ),
        ),
        labelTextStyle: .resolveWith(
          (states) => style(14, 600).copyWith(
            color: states.contains(WidgetState.selected)
                ? colors.link
                : colors.muted,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: colors.tint,
        selectedIconTheme: IconThemeData(color: colors.link),
        unselectedIconTheme: IconThemeData(color: colors.muted),
        selectedLabelTextStyle: style(14, 600).copyWith(color: colors.link),
        unselectedLabelTextStyle: style(14, 600).copyWith(color: colors.muted),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: .circular(14),
          borderSide: BorderSide(color: colors.fieldLine),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: .circular(14),
          borderSide: BorderSide(color: colors.fieldLine),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: .floating,
        shape: rounded,
        contentTextStyle: style(
          16,
          400,
        ).copyWith(color: scheme.onInverseSurface),
      ),
    );
  }
}
