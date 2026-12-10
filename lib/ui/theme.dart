import 'package:material_ui/material_ui.dart';

/// The colours of the residents' app: the deep teal of EivaaNexus with a warm coral for the one big action.
class Palette {
  static const teal = Color(0xFF0E4F5C);
  static const teal2 = Color(0xFF16707F);
  static const tealSoft = Color(0xFFE3F0EF);
  static const bg = Color(0xFFF4F6F5);
  static const card = Colors.white;
  static const ink = Color(0xFF1D2B2F);
  static const muted = Color(0xFF5F7276);
  static const line = Color(0xFFDDE6E5);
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

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Palette.teal, primary: Palette.teal, secondary: Palette.coral, surface: Palette.card, error: Palette.red);
  final base = ThemeData(colorScheme: scheme, scaffoldBackgroundColor: Palette.bg, useMaterial3: true);
  final text = base.textTheme.apply(bodyColor: Palette.ink, displayColor: Palette.ink);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return base.copyWith(
    textTheme: text,
    appBarTheme: const AppBarTheme(backgroundColor: Palette.bg, foregroundColor: Palette.ink, elevation: 0, scrolledUnderElevation: 0, centerTitle: false,
        titleTextStyle: TextStyle(color: Palette.ink, fontSize: 20, fontWeight: FontWeight.w700)),
    cardTheme: CardThemeData(color: Palette.card, elevation: 0, margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Palette.line))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(48, 50), shape: shape, textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 50), shape: shape, foregroundColor: Palette.teal,
        side: const BorderSide(color: Palette.line), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: Palette.teal2, textStyle: const TextStyle(fontWeight: FontWeight.w600))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Palette.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Palette.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Palette.teal2, width: 1.6)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Palette.tealSoft,
      height: 66,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(fontSize: 12, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? Palette.teal : Palette.muted)),
    ),
    chipTheme: base.chipTheme.copyWith(side: const BorderSide(color: Palette.line), backgroundColor: Colors.white, selectedColor: Palette.tealSoft),
    dividerTheme: const DividerThemeData(color: Palette.line, space: 1),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
