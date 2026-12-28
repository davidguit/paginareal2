import 'package:flutter/material.dart';

const violet = Color(0xFF7C4DFF), ink = Color(0xFF2B2250);
const brand = LinearGradient(colors: [Color(0xFF8E6CF0), Color(0xFFB79CFF)]);

/// Identidad visual "Creative Studio": blanco perlado, lavanda y violeta.
ThemeData evromTheme() {
  final colors = ColorScheme.fromSeed(seedColor: violet)
      .copyWith(surface: const Color(0xFFFBF9FF), onSurface: ink);
  RoundedRectangleBorder round(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  final button = round(16);
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFEFE9FF),
        foregroundColor: ink,
        centerTitle: false),
    cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 3,
        shadowColor: const Color(0x337C4DFF),
        shape: round(20)),
    dialogTheme: DialogThemeData(shape: round(24)),
    popupMenuTheme: PopupMenuThemeData(shape: round(16)),
    chipTheme: ChipThemeData(shape: round(12)),
    filledButtonTheme:
        FilledButtonThemeData(style: FilledButton.styleFrom(shape: button)),
    outlinedButtonTheme:
        OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: button)),
    navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Color(0xFFF1ECFF),
        indicatorColor: Color(0xFFD9CCFF)),
    inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF4F1FC),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
  );
}
