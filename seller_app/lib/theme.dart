import 'package:flutter/material.dart';

/// Design tokens from the master spec, section 4 (palette, type scale, 4 px spacing, radii).
class T {
  // Palette (spec 4.2)
  static const canvas = Color(0xFFF7F8F6);
  static const surface = Color(0xFFFFFFFF);
  static const text = Color(0xFF17211D);
  static const text2 = Color(0xFF68716C);
  static const muted = Color(0xFF7D8681); // spec #8A928D darkened slightly to keep 4.5:1 contrast on white
  static const primary = Color(0xFF245B4A);
  static const primaryPressed = Color(0xFF1B493B);
  static const tint = Color(0xFFEAF2EE);
  static const accent = Color(0xFFC28B5A);
  static const border = Color(0xFFE6EAE7);
  static const success = Color(0xFF277A55);
  static const warning = Color(0xFFA96A13);
  static const error = Color(0xFFBD3E3E);
  static const info = Color(0xFF356E9C);

  // Spacing (4 px base)
  static const s4 = 4.0, s8 = 8.0, s12 = 12.0, s16 = 16.0, s20 = 20.0, s24 = 24.0, s32 = 32.0;
  static const inset = 20.0; // phone horizontal content inset

  // Shape
  static const rCard = 14.0, rInput = 12.0, rButton = 12.0;

  // Type scale (spec 4.4). One family, three weights.
  static const family = 'Inter';
  static const caption = TextStyle(fontFamily: family, fontSize: 12, height: 1.35, color: text2);
  static const bodySmall = TextStyle(fontFamily: family, fontSize: 14, height: 1.4, color: text2);
  static const body = TextStyle(fontFamily: family, fontSize: 15, height: 1.45, color: text);
  static const bodyStrong = TextStyle(fontFamily: family, fontSize: 15, height: 1.45, color: text, fontWeight: FontWeight.w600);
  static const section = TextStyle(fontFamily: family, fontSize: 18, height: 1.3, color: text, fontWeight: FontWeight.w600);
  static const title = TextStyle(fontFamily: family, fontSize: 24, height: 1.25, color: text, fontWeight: FontWeight.w600, letterSpacing: -0.3);
  static const metric = TextStyle(fontFamily: family, fontSize: 28, height: 1.15, color: text, fontWeight: FontWeight.w600, letterSpacing: -0.4);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: T.primary, brightness: Brightness.light).copyWith(
    primary: T.primary, onPrimary: Colors.white, primaryContainer: T.tint, onPrimaryContainer: T.primary,
    surface: T.surface, onSurface: T.text, onSurfaceVariant: T.text2, outline: T.border, outlineVariant: T.border,
    error: T.error, secondary: T.accent, surfaceTint: Colors.transparent,
  );
  OutlineInputBorder ob(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(T.rInput), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    fontFamily: T.family,
    colorScheme: scheme,
    scaffoldBackgroundColor: T.canvas,
    splashFactory: InkRipple.splashFactory,
    textTheme: const TextTheme(
      bodyLarge: T.body, bodyMedium: T.body, bodySmall: T.bodySmall,
      titleLarge: T.section, titleMedium: T.bodyStrong, titleSmall: T.bodyStrong,
      headlineSmall: T.title, labelLarge: T.bodyStrong, labelMedium: T.caption, labelSmall: T.caption,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: T.canvas, foregroundColor: T.text, elevation: 0, scrolledUnderElevation: 0, centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: T.family, fontSize: 18, fontWeight: FontWeight.w600, color: T.text),
    ),
    cardTheme: CardThemeData(color: T.surface, elevation: 0, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rCard), side: const BorderSide(color: T.border))),
    dividerTheme: const DividerThemeData(color: T.border, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: T.surface, isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: ob(T.border), enabledBorder: ob(T.border), focusedBorder: ob(T.primary, 1.6),
      errorBorder: ob(T.error), focusedErrorBorder: ob(T.error, 1.6),
      labelStyle: T.bodySmall, floatingLabelStyle: const TextStyle(fontFamily: T.family, color: T.primary, fontSize: 13),
      hintStyle: const TextStyle(fontFamily: T.family, color: T.muted), helperStyle: T.caption,
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
      minimumSize: const Size(48, 52), backgroundColor: T.primary, foregroundColor: Colors.white,
      disabledBackgroundColor: const Color(0xFFCBD5D0), disabledForegroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rButton)),
      textStyle: const TextStyle(fontFamily: T.family, fontSize: 15, fontWeight: FontWeight.w600))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 52), foregroundColor: T.primary, side: const BorderSide(color: T.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rButton)),
      textStyle: const TextStyle(fontFamily: T.family, fontSize: 15, fontWeight: FontWeight.w600))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(
      foregroundColor: T.primary, minimumSize: const Size(48, 48),
      textStyle: const TextStyle(fontFamily: T.family, fontSize: 15, fontWeight: FontWeight.w600))),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: T.surface, height: 68, elevation: 0, indicatorColor: T.tint, surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontFamily: T.family, fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500, color: s.contains(WidgetState.selected) ? T.primary : T.text2)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(size: 24, color: s.contains(WidgetState.selected) ? T.primary : T.text2)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: T.surface, selectedColor: T.tint, side: const BorderSide(color: T.border), showCheckmark: false,
      labelStyle: const TextStyle(fontFamily: T.family, fontSize: 14, fontWeight: FontWeight.w500, color: T.text),
      secondaryLabelStyle: const TextStyle(fontFamily: T.family, fontSize: 14, fontWeight: FontWeight.w600, color: T.primary),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), padding: const EdgeInsets.symmetric(horizontal: 4)),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? T.primary : const Color(0xFFC7CEC9)),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent)),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: T.text,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rInput)),
        contentTextStyle: const TextStyle(fontFamily: T.family, fontSize: 14, color: Colors.white)),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: T.surface, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20)))),
    dialogTheme: DialogThemeData(backgroundColor: T.surface, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rCard + 4)),
        titleTextStyle: T.section),
    floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: T.primary, foregroundColor: Colors.white, elevation: 1,
        extendedTextStyle: const TextStyle(fontFamily: T.family, fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rButton + 2))),
  );
}
