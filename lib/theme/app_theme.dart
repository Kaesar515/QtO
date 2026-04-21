import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color primary = Color(0xFFFFB100);
  static const Color secondary = Color(0xFFFF8A00);

  static const Color background = Color(0xFF050505);
  static const Color surface = Color(0xFF101114);
  static const Color panel = Color(0xFF16181C);
  static const Color softSurface = Color(0xFF1D2023);
  static const Color border = Color(0xFF2A2D33);
  static const Color textMain = Color(0xFFF7F5F1);
  static const Color textDim = Color(0xFFA9AFBA);

  static const Color lightBackground = Color(0xFFF7F3EA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightPanel = Color(0xFFF5EFE2);
  static const Color lightSoftSurface = Color(0xFFECE4D7);
  static const Color lightBorder = Color(0xFFD9D0C0);
  static const Color lightTextMain = Color(0xFF191614);
  static const Color lightTextDim = Color(0xFF3F372F);

  static const List<Color> noteAccents = <Color>[
    Color(0x00000000),
    Color(0xFFE45D5D),
    Color(0xFFE7BE52),
    Color(0xFF5DB46C),
    Color(0xFF5F93F0),
    Color(0xFFE48E51),
  ];

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color pageBackgroundColor(BuildContext context) {
    return isDark(context) ? background : lightBackground;
  }

  static Color cardSurfaceColor(BuildContext context) {
    return isDark(context) ? surface : lightSurface;
  }

  static Color panelSurfaceColor(BuildContext context) {
    return isDark(context) ? panel : lightSurface;
  }

  static Color softSurfaceColor(BuildContext context) {
    return isDark(context) ? softSurface : lightPanel;
  }

  static Color searchSurfaceColor(BuildContext context) {
    return isDark(context) ? const Color(0xFF17191E) : const Color(0xFFF4EEDF);
  }

  static Color borderColorFor(BuildContext context, {double opacity = 1}) {
    final base = isDark(context) ? border : lightBorder;
    return base.withValues(alpha: opacity);
  }

  static Color mutedTextColor(BuildContext context, {double opacity = 1}) {
    final base = isDark(context) ? textDim : lightTextDim;
    return base.withValues(alpha: opacity);
  }

  static Color noteSurfaceColor(BuildContext context, int? colorIndex) {
    final base = cardSurfaceColor(context);
    if (colorIndex == null ||
        colorIndex <= 0 ||
        colorIndex >= noteAccents.length) {
      return base;
    }

    final accent = noteAccents[colorIndex];
    final alpha = isDark(context) ? 0.3 : 0.24;
    return Color.alphaBlend(accent.withValues(alpha: alpha), base);
  }

  static List<BoxShadow> panelShadow(BuildContext context) {
    if (isDark(context)) {
      return const <BoxShadow>[
        BoxShadow(
          color: Color(0x66000000),
          blurRadius: 30,
          offset: Offset(0, 20),
        ),
      ];
    }

    return const <BoxShadow>[
      BoxShadow(
        color: Color(0x180E1218),
        blurRadius: 22,
        offset: Offset(0, 10),
      ),
    ];
  }

  static ThemeData get darkTheme {
    const scheme = ColorScheme.dark(
      primary: primary,
      secondary: secondary,
      surface: surface,
      onSurface: textMain,
      outline: border,
      surfaceContainer: panel,
      surfaceContainerHigh: softSurface,
      surfaceContainerHighest: Color(0xFF23262D),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      primaryColor: primary,
      colorScheme: scheme,
      dividerColor: border,
      textTheme: GoogleFonts.spaceGroteskTextTheme().copyWith(
        displayLarge: GoogleFonts.spaceGrotesk(
          color: textMain,
          fontWeight: FontWeight.bold,
          fontSize: 32,
        ),
        titleLarge: GoogleFonts.spaceGrotesk(
          color: textMain,
          fontWeight: FontWeight.w700,
          fontSize: 24,
        ),
        titleMedium: GoogleFonts.spaceGrotesk(
          color: textMain,
          fontWeight: FontWeight.w700,
          fontSize: 18,
        ),
        titleSmall: GoogleFonts.spaceGrotesk(
          color: textMain,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
        bodyLarge: GoogleFonts.inter(
          color: textDim,
          fontSize: 16,
        ),
        bodyMedium: GoogleFonts.inter(
          color: textDim,
          fontSize: 14,
        ),
        bodySmall: GoogleFonts.inter(
          color: textDim,
          fontSize: 12,
        ),
        labelLarge: GoogleFonts.inter(
          color: textMain,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        labelMedium: GoogleFonts.inter(
          color: textMain,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        labelSmall: GoogleFonts.inter(
          color: textMain,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: panel,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: background,
        selectedItemColor: primary,
        unselectedItemColor: Color(0xFF7A7F89),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.black,
        elevation: 10,
      ),
    );
  }

  static ThemeData get lightTheme {
    const scheme = ColorScheme.light(
      primary: primary,
      secondary: secondary,
      surface: lightSurface,
      onSurface: lightTextMain,
      outline: lightBorder,
      surfaceContainer: lightPanel,
      surfaceContainerHigh: lightSoftSurface,
      surfaceContainerHighest: Color(0xFFE3DAC9),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: lightBackground,
      primaryColor: primary,
      colorScheme: scheme,
      dividerColor: lightBorder,
      textTheme: GoogleFonts.spaceGroteskTextTheme().copyWith(
        displayLarge: GoogleFonts.spaceGrotesk(
          color: lightTextMain,
          fontWeight: FontWeight.bold,
          fontSize: 32,
        ),
        titleLarge: GoogleFonts.spaceGrotesk(
          color: lightTextMain,
          fontWeight: FontWeight.w700,
          fontSize: 24,
        ),
        titleMedium: GoogleFonts.spaceGrotesk(
          color: lightTextMain,
          fontWeight: FontWeight.w700,
          fontSize: 18,
        ),
        titleSmall: GoogleFonts.spaceGrotesk(
          color: lightTextMain,
          fontWeight: FontWeight.w700,
          fontSize: 15,
        ),
        bodyLarge: GoogleFonts.inter(
          color: lightTextDim,
          fontSize: 16,
        ),
        bodyMedium: GoogleFonts.inter(
          color: lightTextDim,
          fontSize: 14,
        ),
        bodySmall: GoogleFonts.inter(
          color: lightTextDim,
          fontSize: 12,
        ),
        labelLarge: GoogleFonts.inter(
          color: lightTextMain,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
        labelMedium: GoogleFonts.inter(
          color: lightTextMain,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        labelSmall: GoogleFonts.inter(
          color: lightTextMain,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: lightSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: lightSurface,
        selectedItemColor: primary,
        unselectedItemColor: Color(0xFF7B7368),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.black,
        elevation: 10,
      ),
    );
  }
}
