import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color primaryColor = Color(0xFF134D85);
  static const Color accentColor = Color(0xFF134D85);
  static const Color surfaceSoft = Color(0xFFF5F7FB);
  static const Color textSecondary = Colors.black54;

  // New light theme using the requested primary color
  static final ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: accentColor,
    scaffoldBackgroundColor: Colors.white,
    colorScheme: ColorScheme.light(
      primary: accentColor,
      secondary: accentColor,
    ),
    appBarTheme: const AppBarTheme(
      elevation: 0,
      backgroundColor: Colors.white,
      foregroundColor: Colors.black87,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: Colors.black87,
      ),
      iconTheme: IconThemeData(color: Colors.black87),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: EdgeInsets.zero,
    ),
    listTileTheme: const ListTileThemeData(iconColor: Colors.black54),
    dividerTheme: const DividerThemeData(
      color: Color(0xFFE0E0E0),
      thickness: 1,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(color: Colors.black87),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: Colors.black87,
      ),
      contentTextStyle: const TextStyle(color: Colors.black54),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: accentColor,
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(color: Colors.white),
    ),
    // Use a professional, highly legible body font for all default text
    // and reserve BebasNeue for display/headline styles.
    textTheme: () {
      final base = GoogleFonts.interTextTheme(
        ThemeData.light().textTheme,
      ).apply(bodyColor: Colors.black87, displayColor: Colors.black87);
      return base.copyWith(
        displayLarge: GoogleFonts.bebasNeue(textStyle: base.displayLarge),
        displayMedium: GoogleFonts.bebasNeue(textStyle: base.displayMedium),
        displaySmall: GoogleFonts.bebasNeue(textStyle: base.displaySmall),
        headlineLarge: GoogleFonts.bebasNeue(textStyle: base.headlineLarge),
        // Removed headlineMedium from BebasNeue to fix "Welcome Back!" all-caps issue
        // headlineMedium: GoogleFonts.bebasNeue(textStyle: base.headlineMedium),
        headlineSmall: GoogleFonts.bebasNeue(textStyle: base.headlineSmall),
        // Removed titleLarge from BebasNeue to fix user name all-caps issue
        // titleLarge: GoogleFonts.bebasNeue(textStyle: base.titleLarge),
      );
    }(),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: accentColor,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(fontWeight: FontWeight.bold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      hintStyle: TextStyle(color: Colors.black45),
      labelStyle: TextStyle(color: Colors.black87),
      prefixIconColor: Colors.black54,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: Color(0xFFE0E0E0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: Color(0xFFE0E0E0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: accentColor, width: 1.6),
      ),
    ),
  );
}
