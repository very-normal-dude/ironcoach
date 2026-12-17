import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'iron_metrics.dart';

/// Centralized theme configuration for IRON COACH.
abstract final class AppTheme {
  /// Builds the dark athletic theme using [AppColors] and `IBM Plex Sans Arabic`.
  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      brightness: Brightness.dark,
      primary: AppColors.kiwiLime,
      onPrimary: AppColors.nearBlack,
      secondary: AppColors.electricBlue,
      onSecondary: AppColors.offWhite,
      surface: AppColors.charcoal,
      onSurface: AppColors.offWhite,
      onSurfaceVariant: AppColors.secondaryGray,
      surfaceContainerHighest: AppColors.charcoalElevated,
      error: AppColors.errorRed,
      onError: AppColors.offWhite,
      outline: AppColors.subtleBorder,
    );

    final baseTextTheme = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
    ).textTheme;

    final plexTextTheme = GoogleFonts.ibmPlexSansArabicTextTheme(baseTextTheme)
        .apply(bodyColor: AppColors.offWhite, displayColor: AppColors.offWhite)
        .copyWith(
          displaySmall: GoogleFonts.ibmPlexSansArabic(
            color: AppColors.offWhite,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
          headlineMedium: GoogleFonts.ibmPlexSansArabic(
            color: AppColors.offWhite,
            fontWeight: FontWeight.w700,
          ),
          headlineSmall: GoogleFonts.ibmPlexSansArabic(
            color: AppColors.offWhite,
            fontWeight: FontWeight.w700,
          ),
          titleLarge: GoogleFonts.ibmPlexSansArabic(
            color: AppColors.offWhite,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: GoogleFonts.ibmPlexSansArabic(
            color: AppColors.offWhite,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: GoogleFonts.ibmPlexSansArabic(
            color: AppColors.offWhite,
            fontWeight: FontWeight.w400,
          ),
          bodyMedium: GoogleFonts.ibmPlexSansArabic(
            color: AppColors.offWhite,
            fontWeight: FontWeight.w400,
          ),
          bodySmall: GoogleFonts.ibmPlexSansArabic(
            color: AppColors.secondaryGray,
            fontWeight: FontWeight.w400,
          ),
          labelLarge: GoogleFonts.ibmPlexSansArabic(
            color: AppColors.offWhite,
            fontWeight: FontWeight.w600,
          ),
          labelSmall: GoogleFonts.ibmPlexSansArabic(
            color: AppColors.secondaryGray,
            fontWeight: FontWeight.w500,
          ),
        );

    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
      borderSide: const BorderSide(color: AppColors.subtleBorder, width: 1),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.nearBlack,
      canvasColor: AppColors.nearBlack,
      textTheme: plexTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.nearBlack,
        foregroundColor: AppColors.offWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: GoogleFonts.ibmPlexSansArabic(
          color: AppColors.offWhite,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.charcoal,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(IronMetrics.cardRadius),
          side: const BorderSide(color: AppColors.subtleBorder, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.charcoal,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.subtleBorder),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.charcoal,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.charcoal,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        hintStyle: GoogleFonts.ibmPlexSansArabic(
          color: AppColors.secondaryGray,
          fontSize: 14,
        ),
        labelStyle: GoogleFonts.ibmPlexSansArabic(
          color: AppColors.secondaryGray,
          fontSize: 14,
        ),
        errorStyle: GoogleFonts.ibmPlexSansArabic(
          color: AppColors.errorRed,
          fontSize: 12,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
          borderSide: const BorderSide(color: AppColors.kiwiLime, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
          borderSide: const BorderSide(color: AppColors.errorRed, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
          borderSide: const BorderSide(color: AppColors.errorRed, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.kiwiLime,
          foregroundColor: AppColors.nearBlack,
          disabledBackgroundColor: AppColors.charcoalElevated,
          disabledForegroundColor: AppColors.secondaryGray,
          elevation: 0,
          minimumSize: const Size(0, IronMetrics.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
          ),
          textStyle: GoogleFonts.ibmPlexSansArabic(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.kiwiLime,
          foregroundColor: AppColors.nearBlack,
          disabledBackgroundColor: AppColors.charcoalElevated,
          disabledForegroundColor: AppColors.secondaryGray,
          minimumSize: const Size(0, IronMetrics.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
          ),
          textStyle: GoogleFonts.ibmPlexSansArabic(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.offWhite,
          side: const BorderSide(color: AppColors.subtleBorder, width: 1),
          minimumSize: const Size(0, IronMetrics.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
          ),
          textStyle: GoogleFonts.ibmPlexSansArabic(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.kiwiLime,
          textStyle: GoogleFonts.ibmPlexSansArabic(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.kiwiLime,
        linearTrackColor: AppColors.charcoalElevated,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.subtleBorder,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.charcoal,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.kiwiLime.withValues(alpha: 0.16),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: AppColors.kiwiLime);
          }
          return const IconThemeData(color: AppColors.secondaryGray);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return GoogleFonts.ibmPlexSansArabic(
              color: AppColors.kiwiLime,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            );
          }
          return GoogleFonts.ibmPlexSansArabic(
            color: AppColors.secondaryGray,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.charcoalElevated,
        contentTextStyle: GoogleFonts.ibmPlexSansArabic(
          color: AppColors.offWhite,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(IronMetrics.controlRadius),
          side: const BorderSide(color: AppColors.subtleBorder),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
