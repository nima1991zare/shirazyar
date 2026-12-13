import 'package:flutter/material.dart';

abstract final class AppColors {
  static const grape = Color(0xFF6D3A7D);
  static const turquoise = Color(0xFF087F8C);
  static const orange = Color(0xFFC76D32);
  static const warm = Color(0xFFFBF6EE);
  static const ink = Color(0xFF1C1917);
  static const error = Color(0xFFB42318);
  static const darkBackground = Color(0xFF171218);
  static const darkSurface = Color(0xFF251F27);
}

abstract final class AppTheme {
  static ThemeData light() => _theme(
    brightness: Brightness.light,
    scheme: ColorScheme.fromSeed(
      seedColor: AppColors.grape,
      brightness: Brightness.light,
      primary: AppColors.grape,
      secondary: AppColors.turquoise,
      tertiary: AppColors.orange,
      surface: Colors.white,
      error: AppColors.error,
    ),
    scaffold: AppColors.warm,
  );

  static ThemeData dark() => _theme(
    brightness: Brightness.dark,
    scheme: ColorScheme.fromSeed(
      seedColor: AppColors.grape,
      brightness: Brightness.dark,
      primary: const Color(0xFFD6A8E5),
      secondary: const Color(0xFF71D2DB),
      tertiary: const Color(0xFFF0A36F),
      surface: AppColors.darkSurface,
      error: const Color(0xFFFFB4AB),
    ),
    scaffold: AppColors.darkBackground,
  );

  static ThemeData _theme({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color scaffold,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      fontFamily: 'Vazirmatn',
    );
    return base.copyWith(
      textTheme: base.textTheme
          .apply(fontFamily: 'Vazirmatn')
          .copyWith(
            bodyLarge: base.textTheme.bodyLarge?.copyWith(height: 1.65),
            bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.65),
            titleLarge: base.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 72,
        indicatorColor: scheme.secondaryContainer,
        labelTextStyle: WidgetStatePropertyAll(
          base.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
      ),
    );
  }
}
