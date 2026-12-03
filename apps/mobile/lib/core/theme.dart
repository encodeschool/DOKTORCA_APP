import 'package:flutter/material.dart';

/// One place for the care palette and shared component shapes.
class AppTheme {
  static const mineral = Color(0xFFF2F5EF);
  static const pine = Color(0xFF173C35);
  static const teal = Color(0xFF0C8176);
  static const citron = Color(0xFFD5E77A);
  static const slate = Color(0xFF60756F);
  static const line = Color(0xFFD8E2DC);

  static ThemeData _build(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: pine,
      secondary: citron,
      brightness: brightness,
    ).copyWith(
      primary: isLight ? teal : const Color(0xFF67C8B7),
      onPrimary: isLight ? Colors.white : pine,
      secondary: citron,
      onSecondary: pine,
      surface: isLight ? Colors.white : const Color(0xFF192824),
      onSurface: isLight ? pine : const Color(0xFFE8F1E9),
      error: isLight ? const Color(0xFFB83C4A) : const Color(0xFFFF9A9F),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      fontFamily: 'Roboto',
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface.withAlpha(isLight ? 218 : 230),
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shadowColor: pine.withAlpha(isLight ? 18 : 32),
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color:
                isLight ? Colors.white.withAlpha(220) : const Color(0xFF31443D),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 50),
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface.withAlpha(isLight ? 206 : 220),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        labelStyle: TextStyle(color: isLight ? slate : const Color(0xFFA3B8AD)),
        hintStyle: TextStyle(color: isLight ? slate : const Color(0xFFA3B8AD)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide:
              BorderSide(color: isLight ? line : const Color(0xFF31443D)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide:
              BorderSide(color: isLight ? line : const Color(0xFF31443D)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: scheme.primary, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: citron.withAlpha(isLight ? 180 : 90),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w700
                  : FontWeight.w500,
            )),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface.withAlpha(isLight ? 238 : 246),
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }

  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);
}
