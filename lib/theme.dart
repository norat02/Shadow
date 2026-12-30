import 'package:flutter/material.dart';

/// Telegram-style palettes (dark and light).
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

  static const Color lightBg = Color(0xFFF4F6F9);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFEEF1F5);
  static const Color lightText = Color(0xFF111B21);
  static const Color lightMuted = Color(0xFF707579);
  static const Color lightBubbleOut = Color(0xFFD9FDD3);
  static const Color lightBubbleIn = Color(0xFFFFFFFF);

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

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color bgOf(BuildContext context) =>
      isDark(context) ? bg : lightBg;
  static Color surfaceOf(BuildContext context) =>
      isDark(context) ? surface : lightSurface;
  static Color cardOf(BuildContext context) =>
      isDark(context) ? card : lightCard;
  static Color mutedOf(BuildContext context) =>
      isDark(context) ? muted : lightMuted;
  static Color bubbleOutOf(BuildContext context) =>
      isDark(context) ? bubbleOut : lightBubbleOut;
  static Color bubbleInOf(BuildContext context) =>
      isDark(context) ? bubbleIn : lightBubbleIn;
  static Color bubbleTextOf(BuildContext context) =>
      isDark(context) ? Colors.white : lightText;
  static Color bubbleTimeOf(BuildContext context) =>
      isDark(context) ? Colors.white54 : const Color(0xFF667781);

  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        background: bg,
        surfaceColor: surface,
        cardColor: card,
        textColor: text,
        mutedColor: muted,
        bubbleColor: card,
      );

  static ThemeData light() => _build(
        brightness: Brightness.light,
        background: lightBg,
        surfaceColor: lightSurface,
        cardColor: lightCard,
        textColor: lightText,
        mutedColor: lightMuted,
        bubbleColor: lightCard,
      );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color surfaceColor,
    required Color cardColor,
    required Color textColor,
    required Color mutedColor,
    required Color bubbleColor,
  }) {
    final isDarkTheme = brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: brightness,
      primary: purple,
      onPrimary: Colors.white,
      secondary: isDarkTheme ? neon : purple,
      onSecondary: isDarkTheme ? Colors.black : Colors.white,
      error: isDarkTheme ? danger : const Color(0xFFD32F2F),
      onError: Colors.white,
      surface: surfaceColor,
      onSurface: textColor,
      surfaceContainerHighest: bubbleColor,
      onSurfaceVariant: mutedColor,
      outline: isDarkTheme ? const Color(0x33FFFFFF) : const Color(0xFFD0D7DE),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceColor,
        foregroundColor: textColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textColor,
          fontSize: 19,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardTheme(
        color: cardColor,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: mutedColor,
        textColor: textColor,
      ),
      dividerTheme: DividerThemeData(
        color: isDarkTheme ? const Color(0x14FFFFFF) : const Color(0x14000000),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        hintStyle: TextStyle(color: mutedColor),
        labelStyle: TextStyle(color: mutedColor),
        prefixIconColor: mutedColor,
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
      snackBarTheme: SnackBarThemeData(
        backgroundColor:
            isDarkTheme ? const Color(0xFF232F3D) : const Color(0xFF303030),
        contentTextStyle: const TextStyle(color: Colors.white),
        behavior: SnackBarBehavior.floating,
      ),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: textColor),
        bodyMedium: TextStyle(color: textColor),
        bodySmall: TextStyle(color: mutedColor),
        titleLarge: TextStyle(color: textColor, fontWeight: FontWeight.bold),
      ),
    );
  }
}
