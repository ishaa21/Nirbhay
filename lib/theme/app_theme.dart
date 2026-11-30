import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    final baseTheme = ThemeData.light();
    final textTheme = GoogleFonts.manropeTextTheme(baseTheme.textTheme);

    const primaryColor = Color(0xFF301427);
    const surfaceColor = Color(0xFFFCF8F9);
    const onSurfaceColor = Color(0xFF1B1B1C);
    const onSurfaceVariantColor = Color(0xFF4E4449);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: surfaceColor,
      primaryColor: primaryColor,
      colorScheme: const ColorScheme.light(
        primary: primaryColor,
        secondary: Color(0xFF705D67),
        surface: surfaceColor,
        onSurface: onSurfaceColor,
        onSurfaceVariant: onSurfaceVariantColor,
        error: Color(0xFFBA1A1A),
        onError: Colors.white,
        outline: Color(0xFFD1C3C9),
        outlineVariant: Color(0xFFE5DCE0),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0x1A301427)),
        ),
      ),
      textTheme: textTheme.copyWith(
        displayLarge: textTheme.displayLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: onSurfaceColor,
        ),
        displayMedium: textTheme.displayMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: onSurfaceColor,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: primaryColor,
        ),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: primaryColor,
        ),
        bodyLarge: textTheme.bodyLarge?.copyWith(color: onSurfaceColor),
        bodyMedium: textTheme.bodyMedium?.copyWith(
          color: onSurfaceVariantColor,
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    final baseTheme = ThemeData.dark();
    final textTheme = GoogleFonts.manropeTextTheme(baseTheme.textTheme);

    const primaryColor = Color(0xFFFFD8ED);
    const surfaceColor = Color(0xFF130912);
    const cardBgColor = Color(0xFF221320);
    const onSurfaceColor = Color(0xFFF5EBF2);
    const onSurfaceVariantColor = Color(0xFFB0A2AA);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: surfaceColor,
      primaryColor: primaryColor,
      colorScheme: const ColorScheme.dark(
        primary: primaryColor,
        secondary: Color(0xFFD9C8D4),
        surface: surfaceColor,
        onSurface: onSurfaceColor,
        onSurfaceVariant: onSurfaceVariantColor,
        error: Color(0xFFFFB4AB),
        onError: Color(0xFF690005),
        outline: Color(0xFF998D94),
        outlineVariant: Color(0xFF4C4449),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: cardBgColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: cardBgColor,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0x33FFFFFF)),
        ),
      ),
      textTheme: textTheme.copyWith(
        displayLarge: textTheme.displayLarge?.copyWith(
          fontFamily: GoogleFonts.manrope().fontFamily,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.02,
        ),
        displayMedium: textTheme.displayMedium?.copyWith(
          fontFamily: GoogleFonts.manrope().fontFamily,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.02,
        ),
        headlineLarge: textTheme.headlineLarge?.copyWith(
          fontFamily: GoogleFonts.manrope().fontFamily,
          fontWeight: FontWeight.w500,
        ),
        headlineMedium: textTheme.headlineMedium?.copyWith(
          fontFamily: GoogleFonts.manrope().fontFamily,
          fontWeight: FontWeight.w500,
        ),
        titleLarge: textTheme.titleLarge?.copyWith(
          fontFamily: GoogleFonts.manrope().fontFamily,
          fontWeight: FontWeight.w700,
        ),
        titleMedium: textTheme.titleMedium?.copyWith(
          fontFamily: GoogleFonts.manrope().fontFamily,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: textTheme.bodyLarge?.copyWith(
          fontFamily: GoogleFonts.manrope().fontFamily,
          fontWeight: FontWeight.w400,
        ),
        bodyMedium: textTheme.bodyMedium?.copyWith(
          fontFamily: GoogleFonts.manrope().fontFamily,
          fontWeight: FontWeight.w400,
        ),
        labelLarge: textTheme.labelLarge?.copyWith(
          fontFamily: GoogleFonts.manrope().fontFamily,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
      // Configure general input decoration theme to match input styling guidelines
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceContainerHigh.withOpacity(0.4),
        border: UnderlineInputBorder(
          borderSide: BorderSide(
            color: AppColors.outlineVariant.withOpacity(0.3),
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(
            color: AppColors.outlineVariant.withOpacity(0.3),
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        focusedBorder: UnderlineInputBorder(
          borderSide: const BorderSide(color: AppColors.primary),
          borderRadius: BorderRadius.circular(8),
        ),
        labelStyle: textTheme.labelLarge?.copyWith(
          color: AppColors.onSurfaceVariant,
          fontSize: 10,
        ),
        hintStyle: textTheme.bodyMedium?.copyWith(color: AppColors.outline),
      ),
      // Configure checkbox style
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primaryDim;
          }
          return null;
        }),
        side: const BorderSide(color: AppColors.outlineVariant, width: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
    );
  }
}
