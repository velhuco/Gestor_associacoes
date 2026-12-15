import 'package:material_ui/material_ui.dart';

/// Tokens from docs/wireframes/wf.css.
class Brand {
  static const accent = Color(0xFF98C43B);
  static const accentDark = Color(0xFF6F9A1F);
  static const accentDeep = Color(0xFF2F4A12);
  static const accentLight = Color(0xFFEEF6DC);
  static const ink = Color(0xFF1C2417);
  static const mid = Color(0xFF6B7466);
  static const line = Color(0xFFE1E5DC);
  static const bg = Color(0xFFF5F7F2);
  static const warn = Color(0xFFE8A317);
  static const warnLight = Color(0xFFFDF3DC);
  static const err = Color(0xFFD64545);
  static const errLight = Color(0xFFFBE5E5);
}

ThemeData appTheme({Color seed = Brand.accent}) {
  final scheme = ColorScheme.fromSeed(seedColor: seed, primary: Brand.accentDark, surface: Colors.white);
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Brand.bg,
    appBarTheme: const AppBarTheme(backgroundColor: Brand.accentDeep, foregroundColor: Colors.white, elevation: 0),
    // Tabs sit on the dark green app bar (athlete record): light text, so every tab can be read and found.
    tabBarTheme: const TabBarThemeData(labelColor: Colors.white, unselectedLabelColor: Color(0xFFD5E3BC),
        indicatorColor: Colors.white, dividerColor: Colors.transparent),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: Colors.white, indicatorColor: Brand.accentLight),
    cardTheme: const CardThemeData(color: Colors.white, elevation: 1, margin: EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14)))),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        backgroundColor: Brand.accentDark, minimumSize: const Size.fromHeight(48), shape: const StadiumBorder())),
    inputDecorationTheme: const InputDecorationTheme(filled: true, fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10)))),
  );
}
