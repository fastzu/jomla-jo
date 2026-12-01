import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class JomlaColors {
  // Brand Palette from jomla.jo Visual Identity
  static const Color navyDark = Color(0xFF0B2239);
  static const Color oceanBlue = Color(0xFF00689D);
  static const Color skyBlue = Color(0xFF29B6F6);
  static const Color mediumBlue = Color(0xFF0288D1);
  static const Color lightSky = Color(0xFF81D4FA);
  static const Color iceBlue = Color(0xFFB3E5FC);
  static const Color iceTint = Color(0xFFEBF7FF);

  // Neutral Surfaces
  static const Color background = Color(0xFFF6F9FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2ECF5);
  static const Color textPrimary = Color(0xFF0B2239);
  static const Color textSecondary = Color(0xFF52667A);
  static const Color textMuted = Color(0xFF8599AD);

  // Semantics
  static const Color success = Color(0xFF10B981);
  static const Color successSoft = Color(0xFFECFDF5);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningSoft = Color(0xFFFFFBEB);
  static const Color danger = Color(0xFFEF4444);
  static const Color dangerSoft = Color(0xFFFEF2F2);
  static const Color whatsapp = Color(0xFF25D366);
}

class JomlaTheme {
  static ThemeData lightTheme() {
    final cairoFamily = GoogleFonts.cairo().fontFamily;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: cairoFamily,
      colorScheme: ColorScheme.fromSeed(
        seedColor: JomlaColors.oceanBlue,
        primary: JomlaColors.oceanBlue,
        onPrimary: Colors.white,
        secondary: JomlaColors.skyBlue,
        onSecondary: JomlaColors.navyDark,
        tertiary: JomlaColors.navyDark,
        surface: JomlaColors.surface,
        error: JomlaColors.danger,
      ),
      scaffoldBackgroundColor: JomlaColors.background,
      appBarTheme: AppBarTheme(
        backgroundColor: JomlaColors.surface,
        foregroundColor: JomlaColors.navyDark,
        elevation: 0,
        scrolledUnderElevation: 2,
        shadowColor: JomlaColors.navyDark.withValues(alpha: 0.08),
        centerTitle: false,
        titleTextStyle: GoogleFonts.cairo(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: JomlaColors.navyDark,
        ),
      ),
      cardTheme: CardThemeData(
        color: JomlaColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: JomlaColors.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: JomlaColors.oceanBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.cairo(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: JomlaColors.navyDark,
          side: const BorderSide(color: JomlaColors.border, width: 1.3),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.cairo(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: JomlaColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: JomlaColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: JomlaColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              const BorderSide(color: JomlaColors.oceanBlue, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: JomlaColors.danger),
        ),
        labelStyle: GoogleFonts.cairo(color: JomlaColors.textSecondary),
        hintStyle: GoogleFonts.cairo(color: JomlaColors.textMuted),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: JomlaColors.iceTint,
        selectedColor: JomlaColors.oceanBlue,
        labelStyle: GoogleFonts.cairo(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        side: BorderSide.none,
      ),
      dividerTheme: const DividerThemeData(
        color: JomlaColors.border,
        thickness: 1,
      ),
    );
  }
}
