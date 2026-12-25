import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../theme/yalla_theme.dart';
import 'app_motion.dart';

/// Frost only floating controls. The border catches light independently of
/// the background so the control remains distinct over a photograph.
class GlassSurface extends StatelessWidget {
  const GlassSurface({super.key, required this.child, this.radius = 32, this.dense = false});
  final Widget child;
  final double radius;
  final bool dense;
  static final _blur = ImageFilter.blur(sigmaX: 15, sigmaY: 15);
  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    final dark = AppColors.isDark;
    final opaque = MediaQuery.highContrastOf(context);
    final tint = dark ? const Color(0xff101522) : const Color(0xfffffcf7);
    final a = dense
        ? 0.76
        : dark
            ? 0.49
            : .58;
    final surface = DecoratedBox(
        decoration: BoxDecoration(
            color: opaque ? tint : null,
            gradient: opaque
                ? null
                : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, stops: const [
                    0,
                    .34,
                    .8,
                    1
                  ], colors: [
                    Color.lerp(tint, Colors.white, dark ? 0.19 : .7)!.withValues(alpha: a + .17),
                    tint.withValues(alpha: a),
                    tint.withValues(alpha: a - .05),
                    tint.withValues(alpha: a + .12)
                  ]),
            borderRadius: corners,
            border: Border.all(width: 1, color: Colors.white.withValues(alpha: dark ? 0.31 : .83))),
        child: Material(type: MaterialType.transparency, child: child));
    return DecoratedBox(
        decoration: BoxDecoration(borderRadius: corners, boxShadow: const [
          BoxShadow(color: Color(0x21071332), blurRadius: 18, offset: Offset(0, 6)),
          BoxShadow(color: Color(0x12071332), blurRadius: 3, offset: Offset(0, 1)),
        ]),
        child: ClipRRect(
            borderRadius: corners, child: opaque ? surface : BackdropFilter(filter: _blur, child: surface)));
  }
}

/// A stable subtree preserves focus and scroll positions across rotations.
class ReadingPane extends StatelessWidget {
  const ReadingPane(this.child, {super.key, this.limit = 740});
  final Widget child;
  final double limit;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final mq = MediaQuery.of(context);
        final w = box.maxWidth.clamp(0.0, limit);
        final inset = (box.maxWidth - w) / 2;
        return Center(
                child: SizedBox(
                    width: w,
                    height: box.maxHeight,
                    child: MediaQuery(
                        data: mq.copyWith(
                            size: Size(w, box.maxHeight),
                            padding: mq.padding.copyWith(
                                left: (mq.padding.left - inset).clamp(0.0, mq.padding.left),
                                right: (mq.padding.right - inset).clamp(0.0, mq.padding.right))),
                        child: child)));
      });
}

/// The page behind the glass: warm cream (or night navy) with soft pools of the
/// brand colours. Without something to look through, glass is just a white box.
class GlassBackdrop extends StatelessWidget {
  const GlassBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.passthrough, children: [
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _Pools(AppColors.isDark)))),
        child,
      ]);
}

class _Pools extends CustomPainter {
  const _Pools(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final page = Offset.zero & size;
    canvas.drawRect(page, Paint()..color = dark ? const Color(0xFF080B14) : const Color(0xFFFCF4EC));
    void pool(double x, double y, double r, Color color) {
      final circle = Rect.fromCircle(center: Offset(size.width * x, size.height * y), radius: size.longestSide * r);
      canvas.drawRect(page,
          Paint()..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(circle));
    }

    pool(.95, .02, .42, dark ? const Color(0x4D2F55DB) : const Color(0x267C9BFF));
    pool(.02, .30, .38, dark ? const Color(0x12D3EF00) : const Color(0x1FDDF25A));
    pool(1.0, .66, .40, dark ? const Color(0x26B5617E) : const Color(0x2EFFB98A));
    pool(.08, .98, .42, dark ? const Color(0x402F55DB) : const Color(0x1F809DFF));
  }

  @override
  bool shouldRepaint(_Pools old) => old.dark != dark;
}

/// A flat glass box for cards, tiles and fields inside a page. No live blur: long
/// lists stay smooth, and the backdrop is already soft.
BoxDecoration glassBox({double radius = Gap.card, Color? color, bool lifted = true}) {
  final dark = AppColors.isDark;
  final base = color ?? AppColors.glass;
  return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.glassLine),
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [
        Color.lerp(base, Colors.white, dark ? .08 : .35)!,
        base,
      ]),
      boxShadow: lifted && !dark
          ? const [BoxShadow(color: Color(0x12071A4D), blurRadius: 16, offset: Offset(0, 6))]
          : null);
}

/// The one bottom sheet of the app: frosted glass with a grabber.
Future<T?> showGlassSheet<T>(BuildContext context,
        {required WidgetBuilder builder, bool isScrollControlled = false}) =>
    showModalBottomSheet<T>(
        context: context,
        sheetAnimationStyle: sheetMotion(context),
        isScrollControlled: isScrollControlled,
        useSafeArea: true,
        showDragHandle: false,
        elevation: 0,
        backgroundColor: Colors.transparent,
        builder: (ctx) => _SheetGlass(child: builder(ctx)));

class _SheetGlass extends StatelessWidget {
  const _SheetGlass({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const corners = BorderRadius.vertical(top: Radius.circular(30));
    final opaque = MediaQuery.highContrastOf(context);
    final body = DecoratedBox(
        decoration: BoxDecoration(
            color: opaque ? AppColors.bg : AppColors.glassSheet,
            borderRadius: corners,
            border: Border.all(color: AppColors.glassLine)),
        child: Material(
            type: MaterialType.transparency,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                  height: 26,
                  child: Center(
                      child: Container(
                          width: 38,
                          height: 5,
                          decoration: BoxDecoration(
                              color: AppColors.label.withValues(alpha: .22),
                              borderRadius: BorderRadius.circular(9))))),
              Flexible(child: child),
            ])));
    return ClipRRect(
        borderRadius: corners,
        child: opaque
            ? body
            : BackdropFilter(filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24), child: body));
  }
}
