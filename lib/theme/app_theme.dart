import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Brand Colors
  static const Color primary = Color(0xFFFFB800);
  static const Color secondary = Color(0xFFFF8A00);
  static const Color background = Color(0xFF000000); // True Black
  static const Color surface = Color(0xFF0F172A);    // Slate 900
  static const Color border = Color(0xFF1E293B);     // Slate 800
  static const Color textMain = Colors.white;
  static const Color textDim = Colors.white70;

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      primaryColor: primary,
      
      colorScheme: const ColorScheme.dark(
        primary: primary,
        secondary: secondary,
        surface: surface,
        onSurface: textMain,
        outline: border,
      ),

      textTheme: GoogleFonts.spaceGroteskTextTheme().copyWith(
        displayLarge: GoogleFonts.spaceGrotesk(
          color: textMain, 
          fontWeight: FontWeight.bold,
          fontSize: 32,
        ),
        titleLarge: GoogleFonts.spaceGrotesk(
          color: textMain, 
          fontWeight: FontWeight.w600,
          fontSize: 24,
        ),
        bodyLarge: GoogleFonts.inter(
          color: textDim,
          fontSize: 16,
        ),
        bodyMedium: GoogleFonts.inter(
          color: textDim,
          fontSize: 14,
        ),
      ),

      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: background,
        selectedItemColor: primary,
        unselectedItemColor: Colors.white38,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),

      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: background,
        elevation: 10,
      ),
    );
  }

  static ThemeData get lightTheme {
    const lightBg = Color(0xFFF5F8F8);
    const lightSurface = Colors.white;
    const lightBorder = Color(0xFFE2E8F0);
    const lightTextMain = Color(0xFF0F172A);
    const lightTextDim = Color(0xFF475569);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: lightBg,
      primaryColor: primary,
      
      colorScheme: const ColorScheme.light(
        primary: primary,
        secondary: secondary,
        surface: lightSurface,
        onSurface: lightTextMain,
        outline: lightBorder,
      ),

      textTheme: GoogleFonts.spaceGroteskTextTheme().copyWith(
        displayLarge: GoogleFonts.spaceGrotesk(
          color: lightTextMain, 
          fontWeight: FontWeight.bold,
          fontSize: 32,
        ),
        titleLarge: GoogleFonts.spaceGrotesk(
          color: lightTextMain, 
          fontWeight: FontWeight.w600,
          fontSize: 24,
        ),
        bodyLarge: GoogleFonts.inter(
          color: lightTextDim,
          fontSize: 16,
        ),
        bodyMedium: GoogleFonts.inter(
          color: lightTextDim,
          fontSize: 14,
        ),
      ),

      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: lightSurface,
        selectedItemColor: primary,
        unselectedItemColor: Colors.black38,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),

      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: lightSurface,
        elevation: 10,
      ),
    );
  }
}
