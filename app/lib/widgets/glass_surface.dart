import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../theme/yalla_theme.dart';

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
        return ColoredBox(
            color: AppColors.bg,
            child: Center(
                child: SizedBox(
                    width: w,
                    height: box.maxHeight,
                    child: MediaQuery(
                        data: mq.copyWith(
                            size: Size(w, box.maxHeight),
                            padding: mq.padding.copyWith(
                                left: (mq.padding.left - inset).clamp(0.0, mq.padding.left),
                                right: (mq.padding.right - inset).clamp(0.0, mq.padding.right))),
                        child: child))));
      });
}
