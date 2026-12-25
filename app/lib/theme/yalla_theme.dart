import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:yalla_netla3/l10n/tr.dart';

Widget _press(BuildContext context, Set<WidgetState> states, Widget? child) {
  final pressed = states.contains(WidgetState.pressed);
  return AnimatedScale(
      scale: pressed && !MediaQuery.disableAnimationsOf(context) ? 0.94 : 1,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Duration(milliseconds: pressed ? 80 : 190),
      curve: pressed ? Curves.easeOut : Curves.easeOutBack,
      child: child);
}

/// Light falling on a filled button: the glass edge and the soft top highlight.
Widget _sheen(BuildContext context, Set<WidgetState> states, Widget? child) =>
    states.contains(WidgetState.disabled)
        ? child ?? const SizedBox()
        : DecoratedBox(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Gap.field),
                border: Border.all(color: const Color(0x4DFFFFFF)),
                gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, .55, 1],
                    colors: [Color(0x38FFFFFF), Color(0x00FFFFFF), Color(0x12FFFFFF)])),
            child: child);

OutlineInputBorder _field(Color line, [double width = 1.2]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Gap.field), borderSide: BorderSide(color: line, width: width));

class AppColors {
  static bool isDark = false;
  static Color _c(int light, int dark) => Color(isDark ? dark : light);

  static Color get bg => _c(0xFFFCF4EC, 0xFF080B14);
  static Color get surface => _c(0xFFFFFFFF, 0xFF1C1C1E); // cards and sheets over bg
  static Color get grouped => _c(0xFFF4EAE0, 0xFF080B14);
  static Color get fill => _c(0xFFF4EAE0, 0xFF1C1C1E); // photo placeholders

  // Liquid Glass. Every card, tile, field and bar is one of these over [GlassBackdrop].
  static Color get glass => _c(0xA6FFFFFF, 0x1FFFFFFF); // cards and fields
  static Color get glassTile => _c(0x99F3E6D8, 0x1AFFFFFF); // beige tiles: actions, categories, services
  static Color get glassLine => _c(0xE6FFFFFF, 0x33FFFFFF); // the edge that catches the light
  static Color get glassSheet => _c(0xD9FCF4EC, 0xD9121726); // sheets, over a blur
  static Color get fillStrong => _c(0xFFE8DDD3, 0xFF2C2C2E);
  static Color get separator => _c(0xFFE8DDD3, 0xFF38383A);
  static Color get border => _c(0xFFD1D1D6, 0xFF48484A);
  static Color get chevron => _c(0xFFC7C7CC, 0xFF5A5A5F);
  static Color get barBg => _c(0xF0FCF5EE, 0xF0161618); // translucent tab bar
  static Color get barLine => _c(0x4D000000, 0x29FFFFFF);
  static Color get mapVeil => _c(0xFFFCF4EC, 0xFF000000); // fades over the map edge

  static Color get label => _c(0xFF000000, 0xFFFFFFFF);
  static Color get onLabel => _c(0xFFFCF4EC, 0xFF000000); // text and icons on a `label` fill
  static Color get secondary => _c(0xFF424752, 0xFF98989F); // 5.2:1 on white, 7.0:1 on black

  static Color get accent => _c(0xFF06278F, 0xFF2F55DB); // Outly navy: fills, white on top in both modes
  static const onAccent = Color(0xFFFFFFFF); // text and icons on an `accent` fill (12.9:1, 6.0:1 dark)
  static const rose = Color(0xFFB5617E); // the logo's pin
  static Color get accentInk => _c(0xFF06278F, 0xFFAEBBFF); // navy text and icons
  static Color get accentOnLabel => _c(0xFFAEBBFF, 0xFF06278F); // brand text on a `label` fill
  static Color get accentTint => _c(0xFFF0FAA4, 0xFF1C1A3A);
  static Color get star => _c(0xFFFFAC00, 0xFFFFBD36); // muted rose: 4.6:1 on white, 8.6:1 on black
  static Color get starEmpty => _c(0xFFD9D9DE, 0xFF3A3A3C);
  static Color get heart => _c(0xFFE5484D, 0xFFFF453A);
  static Color get danger => _c(0xFFD92D20, 0xFFFF453A);
  static Color get amberInk => _c(0xFF9A5B00, 0xFFFFB340); // "closing soon", pending
  static Color get amberTint => _c(0xFFFFF4E5, 0xFF33240A);
  static const me = Color(0xFF0A84FF); // iOS blue: "you are here"
  static Color get hud => _c(0xFF1C1C1E, 0xFF3A3A3C); // toasts

  static Color get catFood => _c(0xFFFFF1E6, 0xFF3A2414);
  static Color get catFoodInk => _c(0xFFB4460B, 0xFFFF9F5A);
  static Color get catCafe => _c(0xFFE5F6F8, 0xFF0F3038);
  static Color get catCafeInk => _c(0xFF0B6E80, 0xFF5AD1E6);
  static Color get catFun => _c(0xFFF1ECFF, 0xFF2A2244);
  static Color get catFunInk => _c(0xFF6A3FD1, 0xFFB39DFF);
}

/// The user's choice in حسابي → المظهر. Saved on the device.
enum Appearance {
  system('تلقائي'),
  light('فاتح'),
  dark('داكن');

  const Appearance(this._label);
  final String _label;
  String get label => tr(_label);
}

final appearance = ValueNotifier<Appearance>(Appearance.system);

class Gap {
  static const pad = 20.0;
  static const radius = 14.0;
  static const card = 20.0;
  static const field = 18.0;
}

/// The lettering of the owner's reference images. Titles and big numbers: a
/// high-contrast serif with a Naskh for Arabic. Everything else: a light, round
/// sans. Always go through these styles, never a bare font name.
class Txt {
  static const brand = 'Outly';
  static const brandArabic = ['OutlyNaskh'];
  static const sans = 'OutlySans';
  static const sansArabic = ['OutlySansArabic'];
  static const largeTitle = TextStyle(
      fontFamily: brand,
      fontFamilyFallback: brandArabic,
      fontSize: 34,
      fontWeight: FontWeight.w700,
      height: 1.25);
  static const title1 = TextStyle(
      fontFamily: brand,
      fontFamilyFallback: brandArabic,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      height: 1.3);
  static const title2 = TextStyle(
      fontFamily: brand,
      fontFamilyFallback: brandArabic,
      fontSize: 23,
      fontWeight: FontWeight.w700,
      height: 1.3);
  static const title3 = TextStyle(
      fontFamily: brand,
      fontFamilyFallback: brandArabic,
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.3);
  /// A venue's name on a card.
  static const name = TextStyle(
      fontFamily: brand,
      fontFamilyFallback: brandArabic,
      fontSize: 18,
      fontWeight: FontWeight.w700,
      height: 1.3);
  static const headline = TextStyle(fontFamily: sans, fontFamilyFallback: sansArabic, fontSize: 17, fontWeight: FontWeight.w600, height: 1.35);
  static const body = TextStyle(fontFamily: sans, fontFamilyFallback: sansArabic, fontSize: 17, height: 1.45);
  static const callout = TextStyle(fontFamily: sans, fontFamilyFallback: sansArabic, fontSize: 16, height: 1.4);
  static const subhead = TextStyle(fontFamily: sans, fontFamilyFallback: sansArabic, fontSize: 15, height: 1.4);
  static TextStyle get secondary => TextStyle(fontFamily: sans, fontFamilyFallback: sansArabic, fontSize: 15, height: 1.4, color: AppColors.secondary);
  static TextStyle get footnote => TextStyle(fontFamily: sans, fontFamilyFallback: sansArabic, fontSize: 13, height: 1.35, color: AppColors.secondary);
  static TextStyle get caption => TextStyle(fontFamily: sans, fontFamilyFallback: sansArabic, fontSize: 12, height: 1.3, color: AppColors.secondary);
}

ThemeData buildTheme() {
  final dark = AppColors.isDark;
  final scheme = (dark ? const ColorScheme.dark() : const ColorScheme.light()).copyWith(
    primary: AppColors.label,
    onPrimary: AppColors.onLabel,
    secondary: AppColors.accent,
    onSecondary: AppColors.onAccent,
    surface: AppColors.bg,
    onSurface: AppColors.label,
    surfaceContainerHighest: AppColors.fill,
    surfaceContainerLow: dark ? AppColors.surface : null,
    surfaceContainer: dark ? AppColors.surface : null,
    surfaceContainerHigh: dark ? AppColors.fillStrong : null,
    outline: AppColors.border,
    error: AppColors.danger,
  );

  final base = ThemeData(
    useMaterial3: true,
    fontFamily: Txt.sans,
    fontFamilyFallback: Txt.sansArabic,
    colorScheme: scheme,
    // iOS behaviour everywhere: swipe-back transitions, bouncing scroll,
    // San Francisco / SF Arabic typography, no Material ink ripples.
    platform: TargetPlatform.iOS,
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: dark ? const Color(0x14FFFFFF) : const Color(0x0F000000),
    hoverColor: Colors.transparent,
    scaffoldBackgroundColor: Colors.transparent, // GlassBackdrop paints the page
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: dark ? Brightness.dark : Brightness.light,
      primaryColor: AppColors.label,
      scaffoldBackgroundColor: Colors.transparent,
      barBackgroundColor: dark ? const Color(0xF2161618) : const Color(0xF2FFFFFF),
      textTheme: CupertinoTextThemeData(
        textStyle: Txt.body.copyWith(color: AppColors.label),
        actionTextStyle: Txt.body.copyWith(color: AppColors.accentInk),
        navTitleTextStyle: Txt.headline.copyWith(color: AppColors.label),
        navLargeTitleTextStyle: Txt.largeTitle.copyWith(color: AppColors.label),
      ),
    ),
  );

  // Material spaces letters out; the brand's sans is set tight, and Arabic must stay joined.
  TextStyle? tight(TextStyle? style) => style?.copyWith(letterSpacing: 0);
  final type = base.textTheme;
  final text = TextTheme(
    displayLarge: tight(type.displayLarge),
    displayMedium: tight(type.displayMedium),
    displaySmall: tight(type.displaySmall),
    headlineLarge: tight(type.headlineLarge),
    headlineMedium: tight(type.headlineMedium),
    headlineSmall: tight(type.headlineSmall),
    titleLarge: tight(type.titleLarge),
    titleMedium: tight(type.titleMedium),
    titleSmall: tight(type.titleSmall),
    bodyLarge: tight(type.bodyLarge),
    bodyMedium: tight(type.bodyMedium),
    bodySmall: tight(type.bodySmall),
    labelLarge: tight(type.labelLarge),
    labelMedium: tight(type.labelMedium),
    labelSmall: tight(type.labelSmall),
  ).apply(bodyColor: AppColors.label, displayColor: AppColors.label);

  return base.copyWith(
    textTheme: text,
    iconTheme: IconThemeData(color: AppColors.label),
    iconButtonTheme: const IconButtonThemeData(
        style: ButtonStyle(foregroundBuilder: _press, minimumSize: WidgetStatePropertyAll(Size.square(44)))),
    dividerTheme: DividerThemeData(color: AppColors.separator, thickness: 0.5, space: 0.5),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.label,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(fontFamily: Txt.sans, fontFamilyFallback: Txt.sansArabic, fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.label),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.onAccent,
        disabledBackgroundColor: AppColors.border,
        disabledForegroundColor: AppColors.onLabel,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.field)),
        textStyle: const TextStyle(fontFamily: Txt.sans, fontFamilyFallback: Txt.sansArabic, fontSize: 17, fontWeight: FontWeight.w600),
      ).copyWith(foregroundBuilder: _press, backgroundBuilder: _sheen),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.label,
        backgroundColor: AppColors.glass,
        side: BorderSide(color: AppColors.glassLine, width: 1.2),
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.field)),
        textStyle: const TextStyle(fontFamily: Txt.sans, fontFamilyFallback: Txt.sansArabic, fontSize: 16, fontWeight: FontWeight.w600),
      ).copyWith(foregroundBuilder: _press),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accentInk,
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontFamily: Txt.sans, fontFamilyFallback: Txt.sansArabic, fontSize: 15, fontWeight: FontWeight.w600),
      ).copyWith(foregroundBuilder: _press),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.glass,
      hintStyle: TextStyle(fontFamily: Txt.sans, fontFamilyFallback: Txt.sansArabic, color: AppColors.secondary, fontSize: 16),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: _field(AppColors.glassLine),
      enabledBorder: _field(AppColors.glassLine),
      disabledBorder: _field(AppColors.separator),
      focusedBorder: _field(AppColors.accentInk, 1.6),
      errorBorder: _field(AppColors.danger),
      focusedErrorBorder: _field(AppColors.danger, 1.6),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: AppColors.accentInk),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.glass,
      selectedColor: AppColors.accent,
      checkmarkColor: AppColors.onAccent,
      side: BorderSide(color: AppColors.glassLine),
      shape: const StadiumBorder(),
      labelStyle: TextStyle(fontFamily: Txt.sans, fontFamilyFallback: Txt.sansArabic, fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.label),
      secondaryLabelStyle:
          const TextStyle(fontFamily: Txt.sans, fontFamilyFallback: Txt.sansArabic, fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.onAccent),
    ),
    cardTheme: CardThemeData(
      color: AppColors.glass,
      elevation: 0,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gap.card), side: BorderSide(color: AppColors.glassLine)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dark ? const Color(0xF2121726) : const Color(0xF2FCF4EC),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28), side: BorderSide(color: AppColors.glassLine)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      constraints: const BoxConstraints(maxWidth: 620),
      backgroundColor: dark ? AppColors.surface : AppColors.bg,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.chevron,
      dragHandleSize: const Size(36, 5),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.hud,
      contentTextStyle: const TextStyle(fontFamily: Txt.sans, fontFamilyFallback: Txt.sansArabic, color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
      // Clears the floating tab bar.
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 76),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: AppColors.label),
  );
}
