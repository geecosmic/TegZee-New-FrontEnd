import 'package:flutter/material.dart';

class AppTheme {
  // ==================== GRADIENTS ====================
  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF1A1433), // Deep rich purple
      Color(0xFF2A1B4D), // Vibrant deep purple
      Color(0xFF16213E), // Dark blue
      Color(0xFF0F2A5E), // Deep blue
      Color(0xFF0C254D), // Navy
    ],
    stops: [0.0, 0.35, 0.65, 0.85, 1.0],
  );

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF7C3AED),
      Color(0xFF9F67FF),
      Color(0xFFCE93D8),
    ],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1F233A), Color(0xFF2A2F4A)],
  );

  // ==================== COLORS ====================
  static const Color primaryColor = Color(0xFF7C3AED);     // Main Brand Purple
  static const Color primaryLight = Color(0xFF9F67FF);
  static const Color accentTeal = Color(0xFF22D3EE);       // Modern accent
  static const Color deepPurple = Color(0xFF4A148C);

  static const Color white = Color(0xFFFFFFFF);
  static const Color textPrimary = Colors.white;
  static const Color textSecondary = Color(0xFFCCD6F0);
  static const Color textMuted = Color(0xFF9CA3AF);

  static const Color cardBg = Color(0xFF1F233A);
  static const Color cardBorder = Color(0xFF374151);

  static const Color black = Color(0xFF000000);
  static const Color red = Color(0xFFE53935);
  static const Color yellow = Color(0xFFFDD835);
  static const Color green = Color(0xFF43A047);
  static const Color orange = Color(0xFFFF9800);

  // ==================== TEXT STYLES ====================
  static const TextStyle headlineLarge = TextStyle(
    fontFamily: 'Roboto',
    fontSize: 32,
    fontWeight: FontWeight.bold,
    color: textPrimary,
  );

  static const TextStyle headlineMedium = TextStyle(
    fontFamily: 'Roboto',
    fontSize: 24,
    fontWeight: FontWeight.bold,
    color: textPrimary,
  );

  static const TextStyle titleLarge = TextStyle(
    fontFamily: 'Roboto',
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: textPrimary,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontFamily: 'Roboto',
    fontSize: 16,
    color: textPrimary,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: 'Roboto',
    fontSize: 14,
    color: textSecondary,
  );

  static const TextStyle labelLarge = TextStyle(
    fontFamily: 'Roboto',
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: textPrimary,
  );

  // Popular Places & Recent Locations
  static const TextStyle popularPlaceTitle = TextStyle(
    fontFamily: 'Roboto',
    fontWeight: FontWeight.w600,
    fontSize: 16,
    color: textPrimary,
  );

  static const TextStyle popularPlaceSubtitle = TextStyle(
    fontFamily: 'Montserrat',
    fontSize: 13,
    color: textSecondary,
  );

  static const TextStyle recentLocationsTitle = TextStyle(
    fontFamily: 'Montserrat',
    fontWeight: FontWeight.w600,
    fontSize: 14,
    color: textPrimary,
  );

  static const TextStyle recentLocationsSubtitle = TextStyle(
    fontFamily: 'Montserrat',
    fontSize: 13,
    color: textSecondary,
  );

  // ==================== BUTTON STYLES ====================
  static ButtonStyle primaryButton = ElevatedButton.styleFrom(
    backgroundColor: primaryColor,
    foregroundColor: Colors.white,
    textStyle: const TextStyle(
      fontFamily: 'Roboto',
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(30),
    ),
    elevation: 3,
  );

  static ButtonStyle outlineButton = OutlinedButton.styleFrom(
    foregroundColor: white,
    side: const BorderSide(color: Colors.white, width: 1.5),
    textStyle: const TextStyle(
      fontFamily: 'Roboto',
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(30),
    ),
  );

  // ==================== APPBAR THEME ====================
  static AppBarTheme appBarTheme = const AppBarTheme(
    backgroundColor: Colors.transparent,
    elevation: 0,
    titleTextStyle: TextStyle(
      fontFamily: 'Montserrat',
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: Colors.white,
    ),
    iconTheme: IconThemeData(color: Colors.white),
  );

  // ==================== INPUT DECORATION ====================
  static InputDecorationTheme customInputDecoration = InputDecorationTheme(
    filled: true,
    fillColor: Colors.white.withOpacity(0.08),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: primaryColor, width: 1.8),
    ),
    hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
    labelStyle: const TextStyle(color: textSecondary),
    prefixIconColor: textSecondary,
    suffixIconColor: textSecondary,
  );

  // ==================== CARD THEME ====================
  static CardThemeData cardTheme = CardThemeData(
    color: cardBg,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: cardBorder, width: 1),
    ),
    margin: const EdgeInsets.symmetric(vertical: 6),
  );

  // ==================== APP THEME ====================
  static ThemeData appTheme = ThemeData(
    useMaterial3: true,
    fontFamily: 'Roboto',
    brightness: Brightness.dark,
    primaryColor: primaryColor,
    scaffoldBackgroundColor: Colors.transparent,
    highlightColor: Colors.transparent,
    splashFactory: NoSplash.splashFactory,
    appBarTheme: appBarTheme,
    textTheme: const TextTheme(
      headlineLarge: headlineLarge,
      headlineMedium: headlineMedium,
      titleLarge: titleLarge,
      bodyLarge: bodyLarge,
      bodyMedium: bodyMedium,
      labelLarge: labelLarge,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(style: primaryButton),
    outlinedButtonTheme: OutlinedButtonThemeData(style: outlineButton),
    inputDecorationTheme: customInputDecoration,
    cardTheme: cardTheme,
    dividerTheme: const DividerThemeData(
      color: Color(0xFF374151),
      thickness: 0.6,
      space: 1,
    ),
  );

  // ==================== EXTRA STYLES ====================
  static const TextStyle generalWallet = TextStyle(
    fontFamily: 'Montserrat',
    fontWeight: FontWeight.w600,
    fontSize: 36,
    color: white,
  );

  static const TextStyle general = TextStyle(
    fontFamily: 'Montserrat',
    fontWeight: FontWeight.w600,
    fontSize: 12,
    color: white,
  );

  static const TextStyle general2 = TextStyle(
    fontFamily: 'Montserrat',
    fontWeight: FontWeight.w600,
    fontSize: 32,
    color: white,
  );

  static const TextStyle general3 = TextStyle(
    fontFamily: 'Montserrat',
    fontWeight: FontWeight.w600,
    fontSize: 22,
    color: white,
  );
}