import 'package:flutter/material.dart';

class AppTheme {
  const AppTheme._();

  static const Color _primaryBlue = Color(0xFF1D63EB);
  static const Color _secondarySky = Color(0xFF0277BD);
  static const Color _lightCanvas = Color(0xFFF4F8FF);
  static const Color _lightBorder = Color(0xFFD2E0F5);

  static const Color _darkCanvas = Color(0xFF0A1220);
  static const Color _darkCard = Color(0xFF111C30);
  static const Color _darkBorder = Color(0xFF233657);

  static final ThemeData _lightTheme = _createLight();
  static final ThemeData _darkTheme = _createDark();

  static ThemeData light() => _lightTheme;
  static ThemeData dark() => _darkTheme;

  static ThemeData _createLight() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _primaryBlue,
      brightness: Brightness.light,
    ).copyWith(
      primary: _primaryBlue,
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFE3EEFF),
      onPrimaryContainer: const Color(0xFF0E347E),
      secondary: _secondarySky,
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFDDF1FF),
      onSecondaryContainer: const Color(0xFF07466E),
      tertiary: const Color(0xFF4E6D96),
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFE7EFFA),
      onTertiaryContainer: const Color(0xFF1F3656),
      surface: Colors.white,
      onSurface: const Color(0xFF0F1F3D),
      onSurfaceVariant: const Color(0xFF4E6284),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFF6F9FF),
      surfaceContainer: const Color(0xFFEDF3FF),
      surfaceContainerHigh: const Color(0xFFE4EEFF),
      surfaceContainerHighest: const Color(0xFFE8EEF8),
      outline: const Color(0xFF9BB2D6),
      outlineVariant: _lightBorder,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackground: _lightCanvas,
      cardBackground: Colors.white,
      cardBorder: _lightBorder.withValues(alpha: 0.85),
      dialogBackground: Colors.white,
      inputFill: const Color(0xFFF7FAFF),
      inputBorder: _lightBorder,
      navBackground: Colors.white,
      navIndicator: const Color(0xFFE0ECFF),
      navSelectedColor: _primaryBlue,
      navUnselectedColor: const Color(0xFF5A6E8C),
      chipBackground: Colors.white,
      linearTrackColor: const Color(0xFFE4EEFF),
      snackBarBackground: const Color(0xFF0F2752),
      snackBarTextColor: Colors.white,
      snackBarActionColor: const Color(0xFF7DD3FC),
    );
  }

  static ThemeData _createDark() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _primaryBlue,
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFF60A5FA),
      onPrimary: const Color(0xFF06204A),
      primaryContainer: const Color(0xFF173A75),
      onPrimaryContainer: const Color(0xFFDBEAFE),
      secondary: const Color(0xFF38BDF8),
      onSecondary: const Color(0xFF04253B),
      secondaryContainer: const Color(0xFF103857),
      onSecondaryContainer: const Color(0xFFE0F2FE),
      tertiary: const Color(0xFF8FA7C7),
      onTertiary: const Color(0xFF0B192E),
      tertiaryContainer: const Color(0xFF1B2E4B),
      onTertiaryContainer: const Color(0xFFDCE8FA),
      surface: _darkCard,
      onSurface: const Color(0xFFF1F5FB),
      onSurfaceVariant: const Color(0xFF9BB0D1),
      surfaceContainerLowest: _darkCanvas,
      surfaceContainerLow: const Color(0xFF132036),
      surfaceContainer: const Color(0xFF17253D),
      surfaceContainerHigh: const Color(0xFF1B2B47),
      surfaceContainerHighest: const Color(0xFF223557),
      outline: const Color(0xFF476089),
      outlineVariant: _darkBorder,
    );

    return _buildTheme(
      colorScheme: colorScheme,
      scaffoldBackground: _darkCanvas,
      cardBackground: _darkCard,
      cardBorder: _darkBorder,
      dialogBackground: const Color(0xFF132036),
      inputFill: const Color(0xFF16243C),
      inputBorder: const Color(0xFF2B4166),
      navBackground: const Color(0xFF0F192B),
      navIndicator: const Color(0xFF1B3B70),
      navSelectedColor: const Color(0xFF93C5FD),
      navUnselectedColor: const Color(0xFF8CA2C4),
      chipBackground: const Color(0xFF142138),
      linearTrackColor: const Color(0xFF223557),
      snackBarBackground: const Color(0xFF1A2D4D),
      snackBarTextColor: const Color(0xFFF1F5FB),
      snackBarActionColor: const Color(0xFF60A5FA),
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Color scaffoldBackground,
    required Color cardBackground,
    required Color cardBorder,
    required Color dialogBackground,
    required Color inputFill,
    required Color inputBorder,
    required Color navBackground,
    required Color navIndicator,
    required Color navSelectedColor,
    required Color navUnselectedColor,
    required Color chipBackground,
    required Color linearTrackColor,
    required Color snackBarBackground,
    required Color snackBarTextColor,
    required Color snackBarActionColor,
  }) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: cardBorder),
        ),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scaffoldBackground,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: dialogBackground,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBackground,
        surfaceTintColor: Colors.transparent,
        indicatorColor: navIndicator,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? navSelectedColor : navUnselectedColor,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? navSelectedColor : navUnselectedColor,
          );
        }),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.primary;
            }
            return cardBackground;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.onPrimary;
            }
            return colorScheme.onSurface;
          }),
          side: WidgetStateProperty.all(
            BorderSide(color: cardBorder),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: chipBackground,
        selectedColor: colorScheme.primaryContainer,
        checkmarkColor: colorScheme.primary,
        side: BorderSide(color: inputBorder),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: colorScheme.primary,
        textColor: colorScheme.onPrimary,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
        linearTrackColor: linearTrackColor,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: snackBarBackground,
        contentTextStyle: TextStyle(color: snackBarTextColor),
        actionTextColor: snackBarActionColor,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
    );
  }
}
