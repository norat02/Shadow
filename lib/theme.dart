import 'package:flutter/material.dart';

/// Telegram-style dark palette.
class ShadowTheme {
  static const Color bg = Color(0xFF0E1621);
  static const Color surface = Color(0xFF17212B);
  static const Color card = Color(0xFF182533);
  static const Color purple = Color(0xFF3390EC);
  static const Color neon = Color(0xFF64B5EF);
  static const Color neonGreen = Color(0xFF4FDB8B);
  static const Color text = Color(0xFFF5F5F5);
  static const Color muted = Color(0xFF7D8B99);
  static const Color danger = Color(0xFFFF5265);
  static const Color bubbleOut = Color(0xFF2B5278);
  static const Color bubbleIn = Color(0xFF182533);

  static const List<Color> avatarColors = [
    Color(0xFFE17076),
    Color(0xFF7BC862),
    Color(0xFF65AADD),
    Color(0xFFEE7A56),
    Color(0xFFA695E7),
    Color(0xFF6EC9CB),
    Color(0xFFFAA774),
  ];

  static Color avatarColor(String seed) {
    if (seed.isEmpty) return avatarColors.first;
    return avatarColors[seed.codeUnitAt(0) % avatarColors.length];
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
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
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 19,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardTheme(
        color: card,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: muted,
        textColor: text,
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0x14FFFFFF),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        hintStyle: const TextStyle(color: muted),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(color: purple, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: purple,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: purple,
          side: const BorderSide(color: purple),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: Color(0xFF232F3D),
        contentTextStyle: TextStyle(color: text),
        behavior: SnackBarBehavior.floating,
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
