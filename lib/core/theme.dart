import 'package:flutter/material.dart';

/// Official verified contact & Pharmacy and Poisons Board (PPB) licence details
/// matching https://pharmacy.lutonhospital.co.ke.
abstract final class LutonBrandInfo {
  static const String brandName = 'Luton Hospital Pharmacy';
  static const String licenceNumber = 'BU202603019';
  static const String ppbCode = 'PPB/N/1186';
  static const String helpline = '0111 003 400';
  static const String helplineIntl = '+254111003400';
  static const String whatsappDisplay = '0726 510 000';
  static const String whatsappDigits = '254726510000';
  static const String email = 'info@lutonhospital.co.ke';
  static const String address = 'China Centre, Ngong Road, Nairobi, Kenya';
  static const String branchName = 'China Centre, Ngong Road, Nairobi';
  static const double originLatitude = -1.299354665308045;
  static const double originLongitude = 36.796933755825656;

  // Live verified policy & support URLs on pharmacy.lutonhospital.co.ke
  static const String privacyPolicyUrl =
      'https://pharmacy.lutonhospital.co.ke/privacy-policy';
  static const String returnsPolicyUrl =
      'https://pharmacy.lutonhospital.co.ke/returns-policy';
  static const String termsUrl =
      'https://pharmacy.lutonhospital.co.ke/terms-and-conditions';
  static const String cookiePolicyUrl =
      'https://pharmacy.lutonhospital.co.ke/cookie-policy';
  static const String deliveryPolicyUrl =
      'https://pharmacy.lutonhospital.co.ke/delivery-policy';
  static const String prescriptionPolicyUrl =
      'https://pharmacy.lutonhospital.co.ke/prescription-policy';
  static const String contactUrl =
      'https://pharmacy.lutonhospital.co.ke/contact-us';
}

/// Centralized Design System tokens for Luton Hospital Pharmacy, aligned with
/// the live web storefront palette and high-trust clinical e-commerce hierarchy.
abstract final class LutonColors {
  // Brand Hospital Greens (matching pharmacy.lutonhospital.co.ke)
  static const Color primaryGreen = Color(0xFF118B44);
  static const Color primaryGreenDark = Color(0xFF0B4F2C);
  static const Color primaryGreenMid = Color(0xFF15803D);
  static const Color primaryGreenLight = Color(0xFF16A34A);
  static const Color primaryGreenTint = Color(0xFFECFDF5);
  static const Color emeraldDeep = Color(0xFF083D22);

  // Backwards-compatible aliases
  static const Color primaryDarkGreen = primaryGreenDark;
  static const Color primarySoftGreen = primaryGreenTint;

  // Clinical Crimson & Urgency Reds (Prices, Upload RX, View CTA, Discounts)
  static const Color accentRed = Color(0xFFDC2626);
  static const Color accentRedDark = Color(0xFFB91C1C);
  static const Color accentRedTint = Color(0xFFFEF2F2);
  static const Color accentSoftRed = accentRedTint;
  static const Color flashOrangeRed = Color(0xFFE11D48);

  // Rating & Low-Stock Ambers
  static const Color amberRating = Color(0xFFF59E0B);
  static const Color ratingAmber = amberRating;
  static const Color amberWarn = Color(0xFFD97706);

  // Crisp Amazon/Clinical Surfaces & Canvas
  static const Color canvasGray = Color(0xFFF4F6F5);
  static const Color background = canvasGray;
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color surface = cardWhite;
  static const Color imageStageBg = Color(0xFFF8FAF9);
  static const Color hairline = Color(0xFFE5E7EB);
  static const Color border = hairline;

  // Typography Neutrals (High-Contrast Slate)
  static const Color inkPrimary = Color(0xFF0F172A);
  static const Color textPrimary = inkPrimary;
  static const Color inkSecondary = Color(0xFF475569);
  static const Color textSecondary = inkSecondary;
  static const Color inkMuted = Color(0xFF94A3B8);
  static const Color textMuted = inkMuted;

  // Semantic Pill Badges
  static const Color rxBadgeBg = Color(0xFFFEF2F2);
  static const Color rxBadgeBorder = Color(0xFFFECACA);
  static const Color otcBadgeBg = Color(0xFFECFDF5);
  static const Color otcBadgeBorder = Color(0xFFA7F3D0);
}

abstract final class LutonTheme {
  static const double cardRadius = 12.0;
  static const String fontFamily = 'PlusJakartaSans';

  static ThemeData get lightTheme {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: LutonColors.primaryGreen,
      brightness: Brightness.light,
    );

    final colorScheme = baseScheme.copyWith(
      primary: LutonColors.primaryGreen,
      onPrimary: Colors.white,
      primaryContainer: LutonColors.primaryGreenTint,
      onPrimaryContainer: LutonColors.primaryGreenDark,
      secondary: LutonColors.accentRed,
      onSecondary: Colors.white,
      secondaryContainer: LutonColors.accentRedTint,
      onSecondaryContainer: LutonColors.accentRed,
      surface: LutonColors.cardWhite,
      onSurface: LutonColors.inkPrimary,
      surfaceContainerLowest: LutonColors.cardWhite,
      surfaceContainerLow: const Color(0xFFF8FAF9),
      surfaceContainer: LutonColors.canvasGray,
      outline: const Color(0xFFCBD5E1),
      outlineVariant: LutonColors.hairline,
      error: LutonColors.accentRed,
      onError: Colors.white,
    );

    const textTheme = TextTheme(
      displaySmall: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.5,
        color: LutonColors.inkPrimary,
      ),
      headlineSmall: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.35,
        color: LutonColors.inkPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w800,
        fontSize: 18,
        letterSpacing: -0.25,
        color: LutonColors.inkPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w700,
        fontSize: 15,
        letterSpacing: -0.15,
        color: LutonColors.inkPrimary,
      ),
      titleSmall: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w700,
        fontSize: 13.5,
        color: LutonColors.inkPrimary,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w500,
        fontSize: 14.5,
        color: LutonColors.inkPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w400,
        fontSize: 13.5,
        color: LutonColors.inkSecondary,
      ),
      bodySmall: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w500,
        fontSize: 12,
        color: LutonColors.inkMuted,
      ),
      labelLarge: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w700,
        fontSize: 13,
      ),
      labelMedium: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w600,
        fontSize: 11.5,
      ),
      labelSmall: TextStyle(
        fontFamily: fontFamily,
        fontWeight: FontWeight.w600,
        fontSize: 10.5,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      textTheme: textTheme,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: LutonColors.canvasGray,
      appBarTheme: const AppBarTheme(
        backgroundColor: LutonColors.primaryGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: LutonColors.cardWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: const BorderSide(color: LutonColors.hairline, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: LutonColors.hairline,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: LutonColors.primaryGreen,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 46),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: LutonColors.primaryGreen,
          minimumSize: const Size(0, 46),
          side: const BorderSide(color: LutonColors.primaryGreen, width: 1.2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: LutonColors.cardWhite,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        hintStyle: const TextStyle(
          fontFamily: fontFamily,
          color: LutonColors.inkMuted,
          fontSize: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: LutonColors.hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: LutonColors.hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide:
              const BorderSide(color: LutonColors.primaryGreen, width: 1.4),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: LutonColors.cardWhite,
        selectedColor: LutonColors.primaryGreen,
        side: const BorderSide(color: LutonColors.hairline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        labelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: LutonColors.inkPrimary,
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: LutonColors.inkPrimary,
        contentTextStyle: const TextStyle(
          fontFamily: fontFamily,
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
