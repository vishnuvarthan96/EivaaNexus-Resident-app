import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The colours of the residents' app: the deep teal of EivaaNexus with a warm coral for the one big action.
class Palette {
  static const teal = Color(0xFF0E4F5C);
  static const teal2 = Color(0xFF16707F);
  static const tealSoft = Color(0xFFE3F0EF);
  static const tealMist = Color(0xFFB9D6D6);
  static const bg = Color(0xFFF4F6F5);
  static const card = Colors.white;
  static const ink = Color(0xFF1D2B2F);
  static const muted = Color(0xFF5F7276);
  static const line = Color(0xFFDDE6E5);
  static const grey = Color(0xFFEEF1F1);
  static const coral = Color(0xFFD4553F);
  static const green = Color(0xFF1F7A4D);
  static const greenBg = Color(0xFFE6F4EC);
  static const amber = Color(0xFF946200);
  static const amberBg = Color(0xFFFFF4DA);
  static const red = Color(0xFFB3261E);
  static const redBg = Color(0xFFFDEEEA);
  static const blueBg = Color(0xFFE7F0FA);
  static const blue = Color(0xFF1F5C99);
}

/// The light status bar (white icons) of the teal pages: the start and the sign-in.
const onTeal = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light, statusBarBrightness: Brightness.dark);

/// The dark status bar (dark icons) of the light pages.
const onLight = SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, statusBarBrightness: Brightness.light);

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Palette.teal, primary: Palette.teal, secondary: Palette.coral, surface: Palette.card, error: Palette.red);
  final base = ThemeData(colorScheme: scheme, scaffoldBackgroundColor: Palette.bg, useMaterial3: true);
  final text = base.textTheme
      .copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(fontSize: 24, fontWeight: FontWeight.w800, height: 1.2),
        titleLarge: base.textTheme.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
        titleMedium: base.textTheme.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 15.5, height: 1.4),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 14.5, height: 1.4),
      )
      .apply(bodyColor: Palette.ink, displayColor: Palette.ink);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: w));
  return base.copyWith(
    textTheme: text,
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.bg,
      foregroundColor: Palette.ink,
      elevation: 0,
      scrolledUnderElevation: 1.5,
      surfaceTintColor: Colors.transparent,
      shadowColor: Color(0x22000000),
      centerTitle: false,
      systemOverlayStyle: onLight,
      titleTextStyle: TextStyle(color: Palette.ink, fontSize: 19, fontWeight: FontWeight.w700),
    ),
    cardTheme: CardThemeData(color: Palette.card, elevation: 0, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Palette.line))),
    filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: const Size(48, 52), shape: shape, textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.1))),
    outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52), shape: shape, foregroundColor: Palette.teal, backgroundColor: Colors.white,
            side: const BorderSide(color: Palette.line), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: Palette.teal2, minimumSize: const Size(44, 44), textStyle: const TextStyle(fontWeight: FontWeight.w700))),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(minimumSize: const Size(44, 44))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: border(Palette.line),
      enabledBorder: border(Palette.line),
      focusedBorder: border(Palette.teal2, 1.8),
      errorBorder: border(Palette.red),
      focusedErrorBorder: border(Palette.red, 1.8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: const TextStyle(color: Color(0xFF8A9A9D)),
      floatingLabelStyle: const TextStyle(color: Palette.teal2, fontWeight: FontWeight.w600),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: const Color(0x22000000),
      elevation: 3,
      indicatorColor: Palette.tealSoft,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontSize: 12, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? Palette.teal : Palette.muted)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? Palette.teal : Palette.muted)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: Colors.white,
        selectedBackgroundColor: Palette.tealSoft,
        selectedForegroundColor: Palette.teal,
        foregroundColor: Palette.muted,
        side: const BorderSide(color: Palette.line),
        minimumSize: const Size(48, 44),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
        side: const BorderSide(color: Palette.line), backgroundColor: Colors.white, selectedColor: Palette.tealSoft, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
    bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, showDragHandle: true, shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24)))),
    dialogTheme: DialogThemeData(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
    listTileTheme: const ListTileThemeData(iconColor: Palette.teal2),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Palette.teal2),
    dividerTheme: const DividerThemeData(color: Palette.line, space: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.ink,
      insetPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentTextStyle: const TextStyle(fontSize: 14.5, color: Colors.white, height: 1.35),
    ),
  );
}
