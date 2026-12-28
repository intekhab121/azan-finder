import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Royal Andalusian Linen, Deep Forest Emerald & Antique Gold palette.
class AppColors {
  AppColors._();

  // Light Palette (Warm Linen + Royal Andalusian Emerald + Antique Gold)
  static const Color canvas = Color(0xFFF7F3E8);
  static const Color surface = Color(0xFFFEFCF6);
  static const Color softContainer = Color(0xFFE5EFE7);
  static const Color softMintTint = Color(0xFFEDE7D5);
  static const Color softBorder = Color(0xFFDFD7C1);

  static const Color primarySage = Color(0xFF0A4630);
  static const Color primaryDeep = Color(0xFF05271B);
  static const Color secondaryJade = Color(0xFF156949);
  static const Color accentGold = Color(0xFFE0AC44);
  static const Color accentGoldLight = Color(0xFFF4D98E);
  static const Color accentGoldBg = Color(0xFFFAF0D7);
  static const Color textPrimary = Color(0xFF0E2219);
  static const Color textSecondary = Color(0xFF5A6B60);

  // Verification Status Indicators
  static const Color verifiedGreen = Color(0xFF167E53);
  static const Color verifiedBg = Color(0xFFE3F0E7);
  static const Color unlistedRed = Color(0xFFC44D4D);
  static const Color unlistedBg = Color(0xFFFAEAEA);
  static const Color pendingAmber = Color(0xFFB58238);
  static const Color pendingBg = Color(0xFFFAF1DC);

  // Dark Palette
  static const Color darkCanvas = Color(0xFF101914);
  static const Color darkSurface = Color(0xFF18251E);
  static const Color darkContainer = Color(0xFF213329);
  static const Color darkPrimaryMint = Color(0xFF6BC295);
  static const Color darkTextPrimary = Color(0xFFEBF3EE);
  static const Color darkTextSecondary = Color(0xFFA3B8AC);
}

class AppTheme {
  AppTheme._();

  static TextTheme _buildTextTheme(TextTheme base, Color primary, Color muted) {
    final jakarta = GoogleFonts.plusJakartaSansTextTheme(base);
    return jakarta.copyWith(
      headlineMedium: GoogleFonts.playfairDisplay(
        fontSize: 27,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: primary,
      ),
      headlineSmall: GoogleFonts.playfairDisplay(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: primary,
      ),
      titleLarge: jakarta.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: primary,
      ),
      titleMedium: jakarta.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: primary,
      ),
      bodyMedium: jakarta.bodyMedium?.copyWith(
        height: 1.38,
        color: primary,
      ),
      bodySmall: jakarta.bodySmall?.copyWith(
        height: 1.35,
        color: muted,
      ),
    );
  }

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
    );
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primarySage,
      brightness: Brightness.light,
      surface: AppColors.surface,
      primary: AppColors.primarySage,
      secondary: AppColors.secondaryJade,
      primaryContainer: AppColors.softContainer,
      onPrimaryContainer: AppColors.textPrimary,
      outline: AppColors.softBorder,
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.canvas,
      textTheme: _buildTextTheme(
        base.textTheme,
        AppColors.textPrimary,
        AppColors.textSecondary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.canvas,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: AppColors.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 1.8,
        shadowColor: const Color(0xFF0A3D29).withValues(alpha: 0.08),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: AppColors.softBorder.withValues(alpha: 0.85),
            width: 0.9,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: const BorderSide(color: AppColors.softBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: const BorderSide(color: AppColors.softBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: const BorderSide(color: AppColors.primarySage, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primarySage,
          foregroundColor: Colors.white,
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
          ),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          backgroundColor: AppColors.surface,
          textStyle: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.w600,
            fontSize: 13.5,
          ),
          side: const BorderSide(color: AppColors.softBorder, width: 1.2),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.softContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.plusJakartaSans(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.primarySage : AppColors.textSecondary,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.primarySage,
        checkmarkColor: Colors.white,
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
        labelStyle: const TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        side: const BorderSide(color: AppColors.softBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return AppColors.primarySage;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primarySage;
          }
          return AppColors.softContainer;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primarySage;
          }
          return AppColors.secondaryJade.withValues(alpha: 0.45);
        }),
      ),
    );
  }

  static ThemeData dark() {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
    );
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.darkPrimaryMint,
      brightness: Brightness.dark,
      surface: AppColors.darkSurface,
      primary: AppColors.darkPrimaryMint,
      primaryContainer: AppColors.darkContainer,
    );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.darkCanvas,
      textTheme: _buildTextTheme(
        base.textTheme,
        AppColors.darkTextPrimary,
        AppColors.darkTextSecondary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkCanvas,
        foregroundColor: AppColors.darkTextPrimary,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
    );
  }
}
