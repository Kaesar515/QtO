import 'package:flutter/material.dart';

class AppTheme {
  static const String headingFontFamily = 'SpaceGrotesk';
  static const String bodyFontFamily = 'Inter';

  static const Color primary = Color(0xFFFFB100);
  static const Color secondary = Color(0xFFFF8A00);
  static const Color support = Color(0xFFF4E2BF);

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

  static const Color success = Color(0xFF5DB46C);
  static const Color warning = Color(0xFFE7BE52);
  static const Color destructive = Color(0xFFE45D5D);
  static const Color info = Color(0xFF5F93F0);

  static const double spaceXs = 8;
  static const double spaceSm = 12;
  static const double spaceMd = 16;
  static const double spaceLg = 20;
  static const double spaceXl = 24;

  static const double radiusXs = 6;
  static const double radiusSm = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 20;
  static const double radiusXl = 24;
  static const double radiusCard = 22;
  static const double radiusSearch = 18;
  static const double radiusSheet = 28;
  static const double radiusDialog = 30;

  static const EdgeInsets dialogInsetPadding = EdgeInsets.all(spaceLg);
  static const EdgeInsets dialogBodyPadding = EdgeInsets.fromLTRB(
    spaceLg,
    18,
    spaceLg,
    spaceLg,
  );
  static const EdgeInsets dialogHeaderPadding = EdgeInsets.fromLTRB(
    spaceLg,
    18,
    spaceLg,
    18,
  );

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

  static Color menuSurfaceColor(BuildContext context) {
    return isDark(context) ? panel : lightSurface;
  }

  static Color softSurfaceColor(BuildContext context) {
    return isDark(context) ? softSurface : lightPanel;
  }

  static Color searchSurfaceColor(BuildContext context) {
    return isDark(context) ? const Color(0xFF17191E) : const Color(0xFFF4EEDF);
  }

  static Color sheetSurfaceColor(BuildContext context) {
    return isDark(context) ? surface : lightSurface;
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

  static RoundedRectangleBorder popupMenuShape(BuildContext context) {
    return RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusXl),
      side: BorderSide(
        color: borderColorFor(context, opacity: 0.92),
      ),
    );
  }

  static RoundedRectangleBorder dialogShape() {
    return RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusDialog),
    );
  }

  static RoundedRectangleBorder bottomSheetShape() {
    return const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(radiusSheet),
      ),
    );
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
      textTheme: _buildTextTheme(
        headingColor: textMain,
        bodyColor: textDim,
        labelColor: textMain,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: panel,
        shape: dialogShape(),
      ),
      popupMenuTheme: _popupMenuTheme(
        backgroundColor: panel,
        foregroundColor: textMain,
        borderColor: border,
      ),
      bottomSheetTheme: _bottomSheetTheme(
        backgroundColor: surface,
      ),
      snackBarTheme: _snackBarTheme(
        backgroundColor: panel,
        foregroundColor: textMain,
      ),
      filledButtonTheme: _filledButtonTheme(
        foregroundColor: Colors.black,
      ),
      outlinedButtonTheme: _outlinedButtonTheme(
        foregroundColor: textMain,
        borderColor: border,
      ),
      textButtonTheme: _textButtonTheme(),
      iconButtonTheme: _iconButtonTheme(
        foregroundColor: textMain,
      ),
      chipTheme: _chipTheme(
        foregroundColor: textMain,
        secondaryForegroundColor: Colors.black,
        backgroundColor: softSurface,
        selectedColor: primary,
        borderColor: border,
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
      textTheme: _buildTextTheme(
        headingColor: lightTextMain,
        bodyColor: lightTextDim,
        labelColor: lightTextMain,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: lightSurface,
        shape: dialogShape(),
      ),
      popupMenuTheme: _popupMenuTheme(
        backgroundColor: lightSurface,
        foregroundColor: lightTextMain,
        borderColor: lightBorder,
      ),
      bottomSheetTheme: _bottomSheetTheme(
        backgroundColor: lightSurface,
      ),
      snackBarTheme: _snackBarTheme(
        backgroundColor: lightSurface,
        foregroundColor: lightTextMain,
      ),
      filledButtonTheme: _filledButtonTheme(
        foregroundColor: Colors.black,
      ),
      outlinedButtonTheme: _outlinedButtonTheme(
        foregroundColor: lightTextMain,
        borderColor: lightBorder,
      ),
      textButtonTheme: _textButtonTheme(),
      iconButtonTheme: _iconButtonTheme(
        foregroundColor: lightTextMain,
      ),
      chipTheme: _chipTheme(
        foregroundColor: lightTextMain,
        secondaryForegroundColor: Colors.black,
        backgroundColor: lightPanel,
        selectedColor: primary,
        borderColor: lightBorder,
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

  static TextTheme _buildTextTheme({
    required Color headingColor,
    required Color bodyColor,
    required Color labelColor,
  }) {
    return TextTheme(
      displayLarge: TextStyle(
        fontFamily: headingFontFamily,
        color: headingColor,
        fontWeight: FontWeight.bold,
        fontSize: 32,
      ),
      titleLarge: TextStyle(
        fontFamily: headingFontFamily,
        color: headingColor,
        fontWeight: FontWeight.w700,
        fontSize: 24,
      ),
      titleMedium: TextStyle(
        fontFamily: headingFontFamily,
        color: headingColor,
        fontWeight: FontWeight.w700,
        fontSize: 18,
      ),
      titleSmall: TextStyle(
        fontFamily: headingFontFamily,
        color: headingColor,
        fontWeight: FontWeight.w700,
        fontSize: 15,
      ),
      bodyLarge: TextStyle(
        fontFamily: bodyFontFamily,
        color: bodyColor,
        fontSize: 16,
      ),
      bodyMedium: TextStyle(
        fontFamily: bodyFontFamily,
        color: bodyColor,
        fontSize: 14,
      ),
      bodySmall: TextStyle(
        fontFamily: bodyFontFamily,
        color: bodyColor,
        fontSize: 12,
      ),
      labelLarge: TextStyle(
        fontFamily: bodyFontFamily,
        color: labelColor,
        fontWeight: FontWeight.w700,
        fontSize: 14,
      ),
      labelMedium: TextStyle(
        fontFamily: bodyFontFamily,
        color: labelColor,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
      labelSmall: TextStyle(
        fontFamily: bodyFontFamily,
        color: labelColor,
        fontWeight: FontWeight.w700,
        fontSize: 11,
      ),
    );
  }

  static PopupMenuThemeData _popupMenuTheme({
    required Color backgroundColor,
    required Color foregroundColor,
    required Color borderColor,
  }) {
    return PopupMenuThemeData(
      color: backgroundColor,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      textStyle: TextStyle(
        fontFamily: bodyFontFamily,
        color: foregroundColor,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusXl),
        side: BorderSide(color: borderColor),
      ),
      menuPadding: const EdgeInsets.all(spaceXs),
    );
  }

  static BottomSheetThemeData _bottomSheetTheme({
    required Color backgroundColor,
  }) {
    return BottomSheetThemeData(
      backgroundColor: backgroundColor,
      modalBackgroundColor: backgroundColor,
      shape: bottomSheetShape(),
    );
  }

  static SnackBarThemeData _snackBarTheme({
    required Color backgroundColor,
    required Color foregroundColor,
  }) {
    return SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: backgroundColor,
      contentTextStyle: TextStyle(
        fontFamily: bodyFontFamily,
        color: foregroundColor,
        fontSize: 14,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusLg),
      ),
    );
  }

  static FilledButtonThemeData _filledButtonTheme({
    required Color foregroundColor,
  }) {
    return FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: primary,
        foregroundColor: foregroundColor,
        padding: const EdgeInsets.symmetric(
          horizontal: spaceMd,
          vertical: spaceSm,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
        ),
      ),
    );
  }

  static OutlinedButtonThemeData _outlinedButtonTheme({
    required Color foregroundColor,
    required Color borderColor,
  }) {
    return OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: foregroundColor,
        side: BorderSide(color: borderColor),
        padding: const EdgeInsets.symmetric(
          horizontal: spaceMd,
          vertical: spaceSm,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
        ),
      ),
    );
  }

  static TextButtonThemeData _textButtonTheme() {
    return TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primary,
        padding: const EdgeInsets.symmetric(
          horizontal: spaceSm,
          vertical: spaceXs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
    );
  }

  static IconButtonThemeData _iconButtonTheme({
    required Color foregroundColor,
  }) {
    return IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: foregroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
      ),
    );
  }

  static ChipThemeData _chipTheme({
    required Color foregroundColor,
    required Color secondaryForegroundColor,
    required Color backgroundColor,
    required Color selectedColor,
    required Color borderColor,
  }) {
    return ChipThemeData(
      labelStyle: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: foregroundColor,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: bodyFontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: secondaryForegroundColor,
      ),
      backgroundColor: backgroundColor,
      selectedColor: selectedColor,
      side: BorderSide(color: borderColor),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusMd),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: spaceSm,
        vertical: spaceXs,
      ),
    );
  }
}
