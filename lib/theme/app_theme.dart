import 'package:flutter/material.dart';

class AppTheme {
  // ── Dark Mode: Deep Obsidian & Electric Cyan HUD ──
  static const Color darkBackground = Color(0xFF07090D);
  static const Color darkSurface = Color(0xFF0D1219);
  static const Color darkCard = Color(0xFF111822);
  static const Color darkCardElevated = Color(0xFF161F2D);

  static const Color cyanAccent = Color(0xFF00E5FF);
  static const Color neonBlue = Color(0xFF3B82F6);
  static const Color cyberPurple = Color(0xFF9D6BFF);

  // ── Light Mode: Crisp Lab Frost HUD ──
  static const Color lightBackground = Color(0xFFEEF3F8);
  static const Color lightSurface = Color(0xFFF6F9FC);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightCyanAccent = Color(0xFF007A8C);
  static const Color lightBlue = Color(0xFF2563EB);
  static const Color lightPurple = Color(0xFF6D28D9);

  // ── Semantic Status Colors ──
  static const Color statusTaken = Color(0xFF00D68F);
  static const Color statusTakenLight = Color(0xFF0E9F6E);
  static const Color statusSkipped = Color(0xFFFF4D6A);
  static const Color statusSnoozed = Color(0xFFFFB020);
  static const Color statusPending = Color(0xFF7B8FA6);
  static const Color lowStockAmber = Color(0xFFF59E0B);

  static const Color primaryTeal = cyanAccent;

  static const List<Color> medicationPalette = [
    Color(0xFF00E5FF), // Electric Cyan
    Color(0xFF3B82F6), // Neon Blue
    Color(0xFF9D6BFF), // Cyber Purple
    Color(0xFF00D68F), // Bio Emerald
    Color(0xFFFFB020), // Solar Amber
    Color(0xFFFF4D6A), // Pulse Coral
    Color(0xFF22D3EE), // Sky Cyan
    Color(0xFF818CF8), // Soft Indigo
  ];

  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static TextStyle monoStyle(
    BuildContext context, {
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double letterSpacing = 0.6,
  }) {
    final theme = Theme.of(context);
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? theme.colorScheme.onSurface,
      letterSpacing: letterSpacing,
      fontFamilyFallback: const ['Consolas', 'Roboto Mono', 'monospace'],
      fontFeatures: tabularFigures,
    );
  }

  static TextStyle hudLabelStyle(
    BuildContext context, {
    double fontSize = 10.5,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double letterSpacing = 1.4,
  }) {
    final theme = Theme.of(context);
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? theme.colorScheme.onSurfaceVariant,
      letterSpacing: letterSpacing,
      fontFamilyFallback: const ['Consolas', 'Roboto Mono', 'monospace'],
      fontFeatures: tabularFigures,
    );
  }

  static ThemeData darkTheme() {
    const colorScheme = ColorScheme.dark(
      primary: cyanAccent,
      onPrimary: Color(0xFF041318),
      secondary: neonBlue,
      onSecondary: Colors.white,
      tertiary: cyberPurple,
      surface: darkSurface,
      onSurface: Color(0xFFEAF3FA),
      onSurfaceVariant: Color(0xFF8DA2B8),
      error: statusSkipped,
      outline: Color(0xFF1E2D3D),
      outlineVariant: Color(0xFF162230),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: darkBackground,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Color(0xFFEAF3FA),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: Color(0xFFEAF3FA),
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: darkCard.withValues(alpha: 0.88),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: cyanAccent.withValues(alpha: 0.16), width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkCardElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: cyanAccent.withValues(alpha: 0.22)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: darkCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: cyanAccent.withValues(alpha: 0.2)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: cyanAccent,
        foregroundColor: const Color(0xFF041318),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurface.withValues(alpha: 0.85),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        labelStyle: const TextStyle(color: Color(0xFF8DA2B8)),
        hintStyle: const TextStyle(color: Color(0xFF5D7288)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: cyanAccent.withValues(alpha: 0.18)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: cyanAccent, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkSurface,
        selectedColor: cyanAccent.withValues(alpha: 0.18),
        checkmarkColor: cyanAccent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: cyanAccent.withValues(alpha: 0.16)),
        labelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFFD5E3F0),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return const Color(0xFF041318);
          return const Color(0xFF7B8FA6);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return cyanAccent;
          return const Color(0xFF1A2432);
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return cyanAccent.withValues(alpha: 0.5);
          }
          return Colors.white.withValues(alpha: 0.16);
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: cyanAccent,
          foregroundColor: const Color(0xFF041318),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: cyanAccent,
          side: BorderSide(color: cyanAccent.withValues(alpha: 0.35)),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.4,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: darkCardElevated,
        contentTextStyle: const TextStyle(
          color: Color(0xFFEAF3FA),
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: cyanAccent.withValues(alpha: 0.3)),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: DividerThemeData(
        color: cyanAccent.withValues(alpha: 0.1),
        thickness: 1,
      ),
    );
  }

  static ThemeData lightTheme() {
    const colorScheme = ColorScheme.light(
      primary: lightCyanAccent,
      onPrimary: Colors.white,
      secondary: lightBlue,
      onSecondary: Colors.white,
      tertiary: lightPurple,
      surface: lightSurface,
      onSurface: Color(0xFF0F1B29),
      onSurfaceVariant: Color(0xFF51657B),
      error: statusSkipped,
      outline: Color(0xFFD1DCE8),
      outlineVariant: Color(0xFFE2EAF2),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: lightBackground,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Color(0xFF0F1B29),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          color: Color(0xFF0F1B29),
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: lightCard.withValues(alpha: 0.92),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: lightCyanAccent.withValues(alpha: 0.16), width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: lightCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: lightCyanAccent.withValues(alpha: 0.18)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: lightCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: lightCyanAccent.withValues(alpha: 0.15)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: lightCyanAccent,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightCard,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: lightCyanAccent.withValues(alpha: 0.18)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFD1DCE8)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: lightCyanAccent, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: lightCard,
        selectedColor: lightCyanAccent.withValues(alpha: 0.14),
        checkmarkColor: lightCyanAccent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: const BorderSide(color: Color(0xFFD1DCE8)),
        labelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFF0F1B29),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return const Color(0xFF6B7F95);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return lightCyanAccent;
          return const Color(0xFFDDE5EE);
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return lightCyanAccent;
          return const Color(0xFFBDCBDA);
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: lightCyanAccent,
          foregroundColor: Colors.white,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: lightCyanAccent,
          side: BorderSide(color: lightCyanAccent.withValues(alpha: 0.4)),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF102030),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: cyanAccent.withValues(alpha: 0.3)),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE2EAF2),
        thickness: 1,
      ),
    );
  }
}
