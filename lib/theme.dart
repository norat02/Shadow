import 'package:flutter/material.dart';

class ShadowTheme {
  static const Color bg = Color(0xFF0A0A0F);
  static const Color surface = Color(0xFF14141F);
  static const Color card = Color(0xFF1C1C2E);
  static const Color purple = Color(0xFF7C3AED);
  static const Color neon = Color(0xFF00F0FF);
  static const Color neonGreen = Color(0xFF00FF88);
  static const Color text = Color(0xFFE6E6F0);
  static const Color muted = Color(0xFF8A8AA0);
  static const Color danger = Color(0xFFFF3B5C);

  static ThemeData dark() {
    final scheme = ColorScheme.dark(
      primary: purple,
      secondary: neon,
      surface: surface,
      error: danger,
      onPrimary: Colors.white,
      onSecondary: Colors.black,
      onSurface: text,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: text,
        elevation: 0,
      ),
      cardTheme: CardTheme(
        color: card,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: neon, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: purple,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        ),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: text),
        bodyMedium: TextStyle(color: text),
        bodySmall: TextStyle(color: muted),
        titleLarge: TextStyle(color: text, fontWeight: FontWeight.bold),
      ),
    );
  }
}
