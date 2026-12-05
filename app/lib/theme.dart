import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design tokens from the mockup: black canvas, neutral greys, one green accent.
class AppColors {
  static const bg = Color(0xFF000000);
  static const surface1 = Color(0xFF141414);
  static const surface2 = Color(0xFF1F1F1F);
  static const surface3 = Color(0xFF2A2A2A);
  static const surfaceActive = Color(0xFF3A3A3A);
  static const border = Color(0xFF333333);
  static const borderStrong = Color(0xFF444444);

  static const text = Color(0xFFFFFFFF);
  static const textSoft = Color(0xFFE6E6E6);
  static const textMuted = Color(0xFFB3B3B3);

  static const accent = Color(0xFF3BD67F);
  static const accentDeep = Color(0xFF0B2A16);
  static const accentLine = Color(0xFF2E7D4F);
  static const heart = Color(0xFFC2410C);
  static const gold = Color(0xFFE8A33D);
  static const danger = Color(0xFFFF6B6B);
  static const me = Color(0xFF4C8DFF);
  static const mapBase = Color(0xFF2A2E3D);
  static const mapLine = Color(0xFF353A4C);
  static const river = Color(0xFF1E3550);
}

class Gap {
  static const pad = 20.0;
  static const radius = 14.0;
}

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.accent,
    onPrimary: Colors.black,
    secondary: AppColors.accent,
    onSecondary: Colors.black,
    surface: AppColors.surface1,
    onSurface: AppColors.text,
    error: AppColors.danger,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, scaffoldBackgroundColor: AppColors.bg);
  final text = GoogleFonts.readexProTextTheme(base.textTheme).apply(bodyColor: AppColors.text, displayColor: AppColors.text);

  OutlineInputBorder border(Color c) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c));

  return base.copyWith(
    textTheme: text,
    appBarTheme: const AppBarTheme(backgroundColor: AppColors.bg, elevation: 0, centerTitle: false),
    dividerColor: AppColors.border,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface2,
      hintStyle: const TextStyle(color: AppColors.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(AppColors.border),
      enabledBorder: border(AppColors.border),
      focusedBorder: border(AppColors.accent),
      errorBorder: border(AppColors.danger),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.black,
        disabledBackgroundColor: AppColors.accent.withValues(alpha: 0.35),
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.radius)),
        textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.accent,
        side: const BorderSide(color: AppColors.accent),
        minimumSize: const Size(0, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.radius)),
        textStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface1,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Colors.white,
      contentTextStyle: text.bodyMedium?.copyWith(color: Colors.black, fontWeight: FontWeight.w700),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.accent : AppColors.borderStrong),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}

/// Shorthand text styles used across screens.
class Txt {
  static const xl = TextStyle(fontSize: 40, fontWeight: FontWeight.w700, height: 1.1);
  static const title = TextStyle(fontSize: 22, fontWeight: FontWeight.w700);
  static const h2 = TextStyle(fontSize: 20, fontWeight: FontWeight.w700);
  static const h3 = TextStyle(fontSize: 18, fontWeight: FontWeight.w700);
  static const strong = TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.35);
  static const body = TextStyle(fontSize: 14, height: 1.6);
  static const small = TextStyle(fontSize: 13, color: AppColors.textMuted);
  static const smallSoft = TextStyle(fontSize: 13, color: AppColors.textSoft);
  static const xs = TextStyle(fontSize: 11, color: AppColors.textMuted);
}
