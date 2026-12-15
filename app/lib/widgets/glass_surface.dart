import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../theme/yalla_theme.dart';

/// Clip the blur to the control; keep the shadow outside the glass.
class GlassSurface extends StatelessWidget {
  const GlassSurface({super.key, required this.child, this.radius = 32, this.dense = false});
  final Widget child;
  final double radius;
  final bool dense;
  static final _blur = ImageFilter.blur(sigmaX: 9, sigmaY: 9);

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    final dark = AppColors.isDark;
    final tint = dark ? const Color(0xff101116) : const Color(0xfffffcf7);
    final alpha = MediaQuery.highContrastOf(context)
        ? 1.0
        : dense
            ? .86
            : dark
                ? .42
                : .52;
    return DecoratedBox(
      decoration: BoxDecoration(
          borderRadius: corners,
          boxShadow: const [BoxShadow(color: Color(0x25081428), blurRadius: 15, offset: Offset(0, 5))]),
      child: ClipRRect(
          borderRadius: corners,
          child: BackdropFilter(
            filter: _blur,
            child: DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [
                      tint.withValues(alpha: (alpha + .15).clamp(0, 1)),
                      tint.withValues(alpha: alpha)
                    ]),
                    borderRadius: corners,
                    border: Border.all(color: Colors.white.withValues(alpha: dark ? .25 : .83), width: .9)),
                child: Material(type: MaterialType.transparency, child: child)),
          )),
    );
  }
}
