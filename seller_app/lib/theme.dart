import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';

/// Design tokens — "Studio Signal" (docs/design-tokens.md).
/// Supersedes master-spec section 4 visuals; features/APIs unchanged.
class T {
  // Palette
  static const canvas = Color(0xFFF3F1EB);
  static const surface = Color(0xFFFFFDF8);
  static const surfaceSoft = Color(0xFFEAE7DF);
  static const ink = Color(0xFF191B1D);
  static const inkSoft = Color(0xFF34383B);
  static const muted = Color(0xFF777A76);
  static const mutedLight = Color(0xFF9A9C96);
  static const line = Color(0xFFE1DED6);
  static const signal = Color(0xFFD9F36A);
  static const signalPressed = Color(0xFFC9E355);
  static const signalInk = Color(0xFF20251A);
  static const lavender = Color(0xFFDAD4FF);
  static const blue = Color(0xFF5E77E8);
  static const success = Color(0xFF267A52);
  static const successSoft = Color(0xFFE4F2E9);
  static const warning = Color(0xFFA96B16);
  static const warningSoft = Color(0xFFFBF0D9);
  static const error = Color(0xFFC3443D);
  static const errorSoft = Color(0xFFF9E9E6);
  static const info = Color(0xFF356E9C);
  static const infoSoft = Color(0xFFE8F0F6);

  // Legacy aliases kept so existing screens compile; map onto the new roles.
  static const text = ink; // primary text
  static const text2 = muted; // secondary/supporting text
  static const primary = ink; // dark accent for icons, links, focus, text buttons
  static const primaryPressed = Color(0xFF0E0F10);
  static const tint = surfaceSoft; // subtle fill (nav indicator, placeholders, chips)
  static const accent = lavender; // one secondary accent block per screen
  static const border = line;

  // Spacing (8 px rhythm; 4 for hairline gaps)
  static const s4 = 4.0, s8 = 8.0, s12 = 12.0, s16 = 16.0, s20 = 20.0, s24 = 24.0, s32 = 32.0, s40 = 40.0, s48 = 48.0;
  static const inset = 20.0; // phone horizontal content inset

  // Shape
  static const rHero = 24.0, rCard = 17.0, rSheet = 26.0, rInput = 12.0, rButton = 12.0, rChip = 10.0, rThumb = 12.0;

  // Type scale (Inter; w700 display/titles, w600 card titles, w500 body).
  static const family = 'Inter';
  static const _tabular = [FontFeature.tabularFigures()];
  static const overline = TextStyle(fontFamily: family, fontSize: 11, height: 1.3, color: muted, fontWeight: FontWeight.w700, letterSpacing: 1.2);
  static const caption = TextStyle(fontFamily: family, fontSize: 12, height: 1.35, color: muted);
  static const label = TextStyle(fontFamily: family, fontSize: 12, height: 1.3, color: ink, fontWeight: FontWeight.w700, letterSpacing: 0.4);
  static const bodySmall = TextStyle(fontFamily: family, fontSize: 13, height: 1.4, color: muted);
  static const body = TextStyle(fontFamily: family, fontSize: 15, height: 1.4, color: ink);
  static const bodyStrong = TextStyle(fontFamily: family, fontSize: 15, height: 1.4, color: ink, fontWeight: FontWeight.w600);
  static const cardTitle = TextStyle(fontFamily: family, fontSize: 16, height: 1.3, color: ink, fontWeight: FontWeight.w700);
  static const section = TextStyle(fontFamily: family, fontSize: 18, height: 1.3, color: ink, fontWeight: FontWeight.w700);
  static const title = TextStyle(fontFamily: family, fontSize: 26, height: 1.25, color: ink, fontWeight: FontWeight.w700, letterSpacing: -0.3);
  static const metric = TextStyle(fontFamily: family, fontSize: 34, height: 1.15, color: ink, fontWeight: FontWeight.w700, letterSpacing: -0.5, fontFeatures: _tabular);
  static const display = metric;

  // Variants for the dark ink hero surface.
  static const heroOverline = TextStyle(fontFamily: family, fontSize: 11, height: 1.3, color: Color(0xFFAFB3AC), fontWeight: FontWeight.w700, letterSpacing: 1.2);
  static const heroMetric = TextStyle(fontFamily: family, fontSize: 34, height: 1.15, color: Color(0xFFFAF9F4), fontWeight: FontWeight.w700, letterSpacing: -0.5, fontFeatures: _tabular);
  static const heroBody = TextStyle(fontFamily: family, fontSize: 13, height: 1.4, color: Color(0xFFAFB3AC));
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: T.ink, brightness: Brightness.light).copyWith(
    primary: T.ink, onPrimary: T.surface, primaryContainer: T.surfaceSoft, onPrimaryContainer: T.ink,
    secondary: T.signal, onSecondary: T.signalInk,
    surface: T.surface, onSurface: T.ink, onSurfaceVariant: T.muted, outline: T.line, outlineVariant: T.line,
    error: T.error, surfaceTint: Colors.transparent,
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
      backgroundColor: T.canvas, foregroundColor: T.ink, elevation: 0, scrolledUnderElevation: 0, centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: T.family, fontSize: 18, fontWeight: FontWeight.w700, color: T.ink),
    ),
    cardTheme: CardThemeData(color: T.surface, elevation: 0, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rCard), side: const BorderSide(color: T.line))),
    dividerTheme: const DividerThemeData(color: T.line, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: T.surface, isDense: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: ob(T.line), enabledBorder: ob(T.line), focusedBorder: ob(T.ink, 1.6),
      errorBorder: ob(T.error), focusedErrorBorder: ob(T.error, 1.6),
      labelStyle: T.bodySmall, floatingLabelStyle: const TextStyle(fontFamily: T.family, color: T.ink, fontSize: 13),
      hintStyle: const TextStyle(fontFamily: T.family, color: T.mutedLight), helperStyle: T.caption,
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
      minimumSize: const Size(48, 52), backgroundColor: T.signal, foregroundColor: T.signalInk,
      disabledBackgroundColor: T.surfaceSoft, disabledForegroundColor: T.mutedLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rButton)),
      textStyle: const TextStyle(fontFamily: T.family, fontSize: 15, fontWeight: FontWeight.w700))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
      minimumSize: const Size(48, 52), foregroundColor: T.ink, side: const BorderSide(color: T.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rButton)),
      textStyle: const TextStyle(fontFamily: T.family, fontSize: 15, fontWeight: FontWeight.w700))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(
      foregroundColor: T.ink, minimumSize: const Size(48, 48),
      textStyle: const TextStyle(fontFamily: T.family, fontSize: 15, fontWeight: FontWeight.w700))),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: T.surface, height: 68, elevation: 0, indicatorColor: T.surfaceSoft, surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontFamily: T.family, fontSize: 11,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500, color: s.contains(WidgetState.selected) ? T.ink : T.muted)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(size: 24, color: s.contains(WidgetState.selected) ? T.ink : T.muted)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: T.surface, selectedColor: T.signal, side: const BorderSide(color: T.line), showCheckmark: false,
      labelStyle: const TextStyle(fontFamily: T.family, fontSize: 13, fontWeight: FontWeight.w500, color: T.ink),
      secondaryLabelStyle: const TextStyle(fontFamily: T.family, fontSize: 13, fontWeight: FontWeight.w700, color: T.signalInk),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rChip)), padding: const EdgeInsets.symmetric(horizontal: 6)),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? T.signalInk : T.surface),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? T.signal : T.surfaceSoft),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent)),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: T.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rInput)),
        contentTextStyle: const TextStyle(fontFamily: T.family, fontSize: 14, color: T.surface)),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: T.surface, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(T.rSheet)))),
    dialogTheme: DialogThemeData(backgroundColor: T.surface, surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rCard + 4)),
        titleTextStyle: T.section),
    floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: T.signal, foregroundColor: T.signalInk, elevation: 1,
        extendedTextStyle: const TextStyle(fontFamily: T.family, fontSize: 15, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rButton + 2))),
  );
}
