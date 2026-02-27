import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Light theme colors - Updated to match GoSpeed Hub logo branding
  static const Color primaryColor = Color(0xFF050B18);
  static const Color accentColor = Color(0xFFFF8C00); // Orange from logo
  static const Color brandBlue = Color(
    0xFF134D85,
  ); // Defined by user for Points Card
  static const Color surfaceSoft = Color(0xFFF5F7FB);
  static const Color textSecondary = Colors.black54;

  // Logo gradient colors for special UI elements
  static const Color logoGreen = Color(0xFF00FF66);
  static const Color logoYellow = Color(0xFFFFD700);
  static const Color logoOrange = Color(0xFFFF8C00);

  // Dark theme colors
  static const Color darkPrimaryColor = Color(
    0xFF00E676,
  ); // Lighter green for dark theme
  static const Color darkAccentColor = Color(
    0xFFFFAB40,
  ); // Lighter orange for dark theme
  static const Color darkSurfaceSoft = Color(0xFF1E1E1E);
  static const Color darkTextSecondary = Colors.white70;

  // New light theme using the requested primary color
  static final ThemeData lightTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: accentColor,
    scaffoldBackgroundColor: Colors.white,
    colorScheme: ColorScheme.light(
      primary: primaryColor,
      secondary: accentColor,
      surface: Colors.white,
      onSurface: Colors.black87,
    ),
    appBarTheme: AppBarTheme(
      elevation: 0,
      backgroundColor: Colors.transparent,
      centerTitle: false,
      iconTheme: const IconThemeData(color: Colors.black87),
      titleTextStyle: GoogleFonts.poppins(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: Colors.black87,
      ),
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
    // Use Poppins as base font and reserve BebasNeue for display/headline styles.
    textTheme: () {
      final base = GoogleFonts.poppinsTextTheme(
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

  // Dark theme definition
  static final ThemeData darkTheme = ThemeData(
    brightness: Brightness.dark,
    primaryColor: darkPrimaryColor,
    scaffoldBackgroundColor: const Color(0xFF121212),
    colorScheme: const ColorScheme.dark(
      primary: darkPrimaryColor,
      secondary: darkAccentColor,
      surface: Color(0xFF1E1E1E),
      onSurface: Colors.white,
      onSurfaceVariant: Colors.white70,
      outline: Color(0xFF424242),
      error: Color(0xFFCF6679),
      onError: Colors.black,
      shadow: Colors.black,
    ),
    appBarTheme: AppBarTheme(
      elevation: 0,
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      centerTitle: false,
      titleTextStyle: GoogleFonts.poppins(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
      iconTheme: const IconThemeData(color: Colors.white),
    ),
    cardTheme: CardThemeData(
      color: const Color(0xFF1E1E1E),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      margin: EdgeInsets.zero,
    ),
    listTileTheme: const ListTileThemeData(iconColor: Colors.white70),
    dividerTheme: const DividerThemeData(
      color: Color(0xFF424242),
      thickness: 1,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(color: Colors.white),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF1E1E1E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
      contentTextStyle: const TextStyle(color: Colors.white70),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: darkPrimaryColor,
      behavior: SnackBarBehavior.floating,
      contentTextStyle: TextStyle(color: Colors.white),
    ),
    textTheme: () {
      final base = GoogleFonts.poppinsTextTheme(
        ThemeData.dark().textTheme,
      ).apply(bodyColor: Colors.white, displayColor: Colors.white);
      return base.copyWith(
        displayLarge: GoogleFonts.bebasNeue(textStyle: base.displayLarge),
        displayMedium: GoogleFonts.bebasNeue(textStyle: base.displayMedium),
        displaySmall: GoogleFonts.bebasNeue(textStyle: base.displaySmall),
        headlineLarge: GoogleFonts.bebasNeue(textStyle: base.headlineLarge),
        headlineSmall: GoogleFonts.bebasNeue(textStyle: base.headlineSmall),
      );
    }(),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: darkPrimaryColor,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(fontWeight: FontWeight.bold),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Color(0xFF1E1E1E),
      hintStyle: TextStyle(color: Colors.white54),
      labelStyle: TextStyle(color: Colors.white),
      prefixIconColor: Colors.white70,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: Color(0xFF424242)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: Color(0xFF424242)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
        borderSide: BorderSide(color: darkPrimaryColor, width: 1.6),
      ),
    ),
  );

  // Theme-aware color getters
  static Color getPrimaryColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? darkPrimaryColor
        : primaryColor;
  }

  static Color getSurfaceColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF1E1E1E)
        : Colors.white;
  }

  static Color getOnSurfaceColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : Colors.black87;
  }

  static Color getOnSurfaceVariantColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white70
        : Colors.black54;
  }
}
