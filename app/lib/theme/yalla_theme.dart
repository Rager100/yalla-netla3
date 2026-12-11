import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Design tokens v4 — light, iOS-native, photo-first.
///
/// White canvas and iOS system greys, black primary actions, the brand green
/// as a fill (always with black text on it) and a darker green for text/icons
/// on white. Every text pair below measures at least 4.5:1, icons at least 3:1.
class AppColors {
  static const bg = Color(0xFFFFFFFF);
  static const grouped = Color(0xFFF2F2F7); // iOS systemGroupedBackground
  static const fill = Color(0xFFF2F2F7); // inputs, chips
  static const fillStrong = Color(0xFFE5E5EA);
  static const separator = Color(0xFFE5E5EA);
  static const border = Color(0xFFD1D1D6);

  static const label = Color(0xFF000000);
  static const secondary = Color(0xFF6C6C70); // 5.2:1 on white

  static const accent = Color(0xFF3BD67F); // brand green: fills only
  static const accentInk = Color(0xFF0B7A3E); // brand green for text on white (5.4:1)
  static const accentTint = Color(0xFFE8FAF0);
  static const star = Color(0xFF12A05C);
  static const starEmpty = Color(0xFFD9D9DE);
  static const heart = Color(0xFFE5484D);
  static const danger = Color(0xFFD92D20);
  static const amberInk = Color(0xFF9A5B00); // "closing soon", pending (5.0:1 on its tint)
  static const amberTint = Color(0xFFFFF4E5);
  static const me = Color(0xFF0A84FF); // iOS blue: "you are here"
  static const hud = Color(0xFF1C1C1E); // toasts

  static const catFood = Color(0xFFFFF1E6);
  static const catFoodInk = Color(0xFFB4460B);
  static const catCafe = Color(0xFFE5F6F8);
  static const catCafeInk = Color(0xFF0B6E80);
  static const catFun = Color(0xFFF1ECFF);
  static const catFunInk = Color(0xFF6A3FD1);
}

class Gap {
  static const pad = 20.0;
  static const radius = 14.0;
}

/// iOS-like type scale (system font: SF Arabic on iPhone).
class Txt {
  static const largeTitle = TextStyle(fontSize: 34, fontWeight: FontWeight.w700, height: 1.15);
  static const title1 = TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1.2);
  static const title2 = TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.25);
  static const title3 = TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.3);
  static const headline = TextStyle(fontSize: 17, fontWeight: FontWeight.w600, height: 1.35);
  static const body = TextStyle(fontSize: 17, height: 1.45);
  static const callout = TextStyle(fontSize: 16, height: 1.4);
  static const subhead = TextStyle(fontSize: 15, height: 1.4);
  static const secondary = TextStyle(fontSize: 15, height: 1.4, color: AppColors.secondary);
  static const footnote = TextStyle(fontSize: 13, height: 1.35, color: AppColors.secondary);
  static const caption = TextStyle(fontSize: 12, height: 1.3, color: AppColors.secondary);
}

ThemeData buildTheme() {
  const scheme = ColorScheme.light(
    primary: AppColors.label,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    onSecondary: Colors.black,
    surface: AppColors.bg,
    onSurface: AppColors.label,
    surfaceContainerHighest: AppColors.fill,
    outline: AppColors.border,
    error: AppColors.danger,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    // iOS behaviour everywhere: swipe-back transitions, bouncing scroll,
    // San Francisco / SF Arabic typography, no Material ink ripples.
    platform: TargetPlatform.iOS,
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: const Color(0x0F000000),
    hoverColor: Colors.transparent,
    scaffoldBackgroundColor: AppColors.bg,
    cupertinoOverrideTheme: const CupertinoThemeData(
      brightness: Brightness.light,
      primaryColor: AppColors.label,
      scaffoldBackgroundColor: AppColors.bg,
      barBackgroundColor: Color(0xF2FFFFFF),
    ),
  );

  final text = base.textTheme.apply(bodyColor: AppColors.label, displayColor: AppColors.label);

  return base.copyWith(
    textTheme: text,
    iconTheme: const IconThemeData(color: AppColors.label),
    dividerTheme: const DividerThemeData(color: AppColors.separator, thickness: 0.5, space: 0.5),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.label,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.label),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.label,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.border,
        disabledForegroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.label,
        side: const BorderSide(color: AppColors.label, width: 1.2),
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.label,
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.fill,
      hintStyle: const TextStyle(color: AppColors.secondary, fontSize: 16),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.label, width: 1.2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.2),
      ),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: AppColors.accentInk),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.bg,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Color(0xFFC7C7CC),
      dragHandleSize: Size(36, 5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.hud,
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.label),
  );
}
