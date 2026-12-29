import 'package:material_ui/material_ui.dart';

/// ATTENIX Visual Language Tokens from ATTENIX_UI_UX_Prompt.
class AttenixColors {
  // Primary Brand Tokens
  static const Color ink = Color(0xFF142143);
  static const Color indigo = Color(0xFF4938C9);
  static const Color indigoBright = Color(0xFF6B5CE7);
  static const Color mint = Color(0xFF80E6CD);
  static const Color canvas = Color(0xFFF5F7FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color mutedInk = Color(0xFF4B5874);
  static const Color border = Color(0xFFE0E6F2);
  static const Color midnightNavy = Color(0xFF090B1F);

  // Dark Mode Tokens (independently checked contrast)
  static const Color darkCanvas = Color(0xFF0B1024);
  static const Color darkSurface = Color(0xFF141B36);
  static const Color darkSurfaceElevated = Color(0xFF1C2547);
  static const Color darkBorder = Color(0xFF28335C);
  static const Color darkText = Color(0xFFF5F7FC);
  static const Color darkMutedText = Color(0xFFB3BED6);

  // Semantic Status Colors (always paired with icon + label)
  static const Color present = Color(0xFF0E7A53);
  static const Color presentBg = Color(0xFFE5F6EF);
  static const Color absent = Color(0xFFC5283D);
  static const Color absentBg = Color(0xFFFDECEF);
  static const Color late = Color(0xFFB4690E);
  static const Color lateBg = Color(0xFFFFF4E0);
  static const Color od = Color(0xFF1B5FB8);
  static const Color odBg = Color(0xFFE9F2FD);
  static const Color unmarked = Color(0xFF5A657A);
  static const Color unmarkedBg = Color(0xFFEEF1F7);

  static const Color darkPresent = Color(0xFF5AD8A6);
  static const Color darkAbsent = Color(0xFFFF7A8B);
  static const Color darkLate = Color(0xFFFFC166);
  static const Color darkOd = Color(0xFF7CB4FF);
  static const Color darkUnmarked = Color(0xFF9AA7C0);
}

class AttenixTheme {
  static const double spacing = 8.0;
  static const double screenMargin = 16.0;
  static const double panelRadius = 16.0;
  static const double controlRadius = 12.0;
  static const double minTouchTarget = 48.0;

  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: AttenixColors.indigo,
      onPrimary: Colors.white,
      secondary: AttenixColors.mint,
      onSecondary: AttenixColors.ink,
      surface: AttenixColors.surface,
      onSurface: AttenixColors.ink,
      error: AttenixColors.absent,
      onError: Colors.white,
      outline: AttenixColors.border,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AttenixColors.canvas,
      dividerColor: AttenixColors.border,
      textTheme: _buildTextTheme(AttenixColors.ink, AttenixColors.mutedInk),
      appBarTheme: const AppBarTheme(
        backgroundColor: AttenixColors.surface,
        foregroundColor: AttenixColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: AttenixColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(panelRadius),
          side: const BorderSide(color: AttenixColors.border),
        ),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AttenixColors.indigo,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AttenixColors.ink,
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: AttenixColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AttenixColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: AttenixColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: AttenixColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: AttenixColors.indigo, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AttenixColors.surface,
        indicatorColor: AttenixColors.mint.withValues(alpha: 0.42),
        elevation: 2,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AttenixColors.ink : AttenixColors.mutedInk,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AttenixColors.ink : AttenixColors.mutedInk,
            size: 22,
          );
        }),
      ),
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AttenixColors.indigoBright,
      onPrimary: Colors.white,
      secondary: AttenixColors.mint,
      onSecondary: AttenixColors.ink,
      surface: AttenixColors.darkSurface,
      onSurface: AttenixColors.darkText,
      error: AttenixColors.darkAbsent,
      onError: AttenixColors.midnightNavy,
      outline: AttenixColors.darkBorder,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AttenixColors.darkCanvas,
      dividerColor: AttenixColors.darkBorder,
      textTheme: _buildTextTheme(AttenixColors.darkText, AttenixColors.darkMutedText),
      appBarTheme: const AppBarTheme(
        backgroundColor: AttenixColors.darkSurface,
        foregroundColor: AttenixColors.darkText,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: AttenixColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(panelRadius),
          side: const BorderSide(color: AttenixColors.darkBorder),
        ),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AttenixColors.indigoBright,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AttenixColors.darkText,
          minimumSize: const Size(48, 48),
          side: const BorderSide(color: AttenixColors.darkBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(controlRadius),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AttenixColors.darkSurfaceElevated,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: AttenixColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: AttenixColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(controlRadius),
          borderSide: const BorderSide(color: AttenixColors.mint, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AttenixColors.darkSurface,
        indicatorColor: AttenixColors.mint.withValues(alpha: 0.25),
        elevation: 2,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AttenixColors.mint : AttenixColors.darkMutedText,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AttenixColors.mint : AttenixColors.darkMutedText,
            size: 22,
          );
        }),
      ),
    );
  }

  static TextTheme _buildTextTheme(Color primary, Color secondary) {
    return TextTheme(
      headlineMedium: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: primary, height: 1.2, letterSpacing: -0.5),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: primary, height: 1.25),
      titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: primary, height: 1.25),
      bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: primary, height: 1.4),
      bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: secondary, height: 1.4),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: primary),
      labelSmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: secondary),
    );
  }

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];
}
