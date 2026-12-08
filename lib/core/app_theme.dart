import 'package:material_ui/material_ui.dart';

class AppTheme {
  static const Color background = Color(0xFFFFF7EC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF2B2D42);
  static const Color mutedInk = Color(0xFF64748B);
  static const Color coral = Color(0xFFFF6B6B);
  static const Color sunny = Color(0xFFFFB703);
  static const Color mint = Color(0xFF06D6A0);
  static const Color sky = Color(0xFF118AB2);
  static const Color grape = Color(0xFF8338EC);

  static ThemeData build() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: coral,
        surface: background,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: background,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: ink,
        displayColor: ink,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
