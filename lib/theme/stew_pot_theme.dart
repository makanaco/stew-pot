import 'package:material_ui/material_ui.dart';

class StewPotColors {
  static const Color terracotta = Color(0xFFC85A32);
  static const Color terracottaDeep = Color(0xFF9F3E1D);
  static const Color terracottaSoft = Color(0xFFFBE9E1);
  static const Color sage = Color(0xFF3B6E52);
  static const Color sageSoft = Color(0xFFE6F1EB);
  static const Color saffron = Color(0xFFD8973C);
  static const Color saffronSoft = Color(0xFFFDF3E1);
  static const Color cream = Color(0xFFFAF6F0);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color charcoal = Color(0xFF1E2320);
  static const Color mutedInk = Color(0xFF5D655F);
  static const Color border = Color(0xFFE6DFD5);
  static const Color danger = Color(0xFFC0392B);
  static const Color dangerSoft = Color(0xFFFCEAE8);
}

class StewPotTheme {
  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: StewPotColors.terracotta,
      brightness: Brightness.light,
      primary: StewPotColors.terracotta,
      onPrimary: Colors.white,
      secondary: StewPotColors.sage,
      onSecondary: Colors.white,
      tertiary: StewPotColors.saffron,
      surface: StewPotColors.cream,
      onSurface: StewPotColors.charcoal,
      error: StewPotColors.danger,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: StewPotColors.cream,
      appBarTheme: const AppBarTheme(
        backgroundColor: StewPotColors.cream,
        foregroundColor: StewPotColors.charcoal,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: StewPotColors.charcoal,
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: StewPotColors.cardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: StewPotColors.border, width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: StewPotColors.cardSurface,
        selectedColor: StewPotColors.terracottaSoft,
        side: const BorderSide(color: StewPotColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: StewPotColors.charcoal,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: StewPotColors.cardSurface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: StewPotColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: StewPotColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              const BorderSide(color: StewPotColors.terracotta, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: StewPotColors.terracotta,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: StewPotColors.charcoal,
          side: const BorderSide(color: StewPotColors.border, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        constraints: BoxConstraints(maxWidth: 680),
        clipBehavior: Clip.antiAlias,
      ),
      scrollbarTheme: ScrollbarThemeData(
        radius: const Radius.circular(999),
        thickness: WidgetStateProperty.all(6),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.dragged)) {
            return StewPotColors.terracotta.withValues(alpha: 0.55);
          }
          return StewPotColors.mutedInk.withValues(alpha: 0.25);
        }),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: StewPotColors.cardSurface,
        indicatorColor: StewPotColors.terracottaSoft,
        elevation: 2,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? StewPotColors.terracottaDeep
                : StewPotColors.mutedInk,
          );
        }),
      ),
    );
  }
}
