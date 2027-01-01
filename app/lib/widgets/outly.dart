import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/yalla_theme.dart';
import '../l10n/tr.dart';
import 'glass_surface.dart';
import 'yalla_widgets.dart';

const lime = Color(0xffd3ef00);
BoxDecoration panel({Color? color, double radius = Gap.card}) => glassBox(color: color, radius: radius);

class OutlyHeader extends StatelessWidget {
  const OutlyHeader(
      {super.key, this.back, this.trailing, this.heading, this.beforeBell, this.logoLeft = false});
  final Widget? trailing, beforeBell;
  final bool logoLeft;
  final String? heading;
  final VoidCallback? back;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Row(textDirection: logoLeft ? TextDirection.ltr : null, children: [
      if (back != null) IconButton(onPressed: back, icon: const BackButtonIcon()),
      if (heading != null)
        Expanded(child: Text(heading!, style: Txt.largeTitle, maxLines: 1, overflow: TextOverflow.ellipsis))
      else ...[
        Text('Outly',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
                fontFamily: 'Outly',
                fontSize: 31,
                fontStyle: FontStyle.italic,
                color: AppColors.isDark ? Colors.white : const Color(0xff0a1a5c))),
        Padding(
            padding: const EdgeInsets.only(bottom: 25),
            child: Spark(size: 15, color: AppColors.accentInk)),
        if (beforeBell == null) const Spacer()
      ],
      if (beforeBell != null)
        Expanded(
            child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(fit: BoxFit.scaleDown, child: beforeBell!))),
      IconButton(
          tooltip: isEn ? 'Updates' : 'المستجدات',
          style: IconButton.styleFrom(
              fixedSize: const Size.square(38),
              minimumSize: const Size.square(38),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.padded,
              backgroundColor: AppColors.glass, side: BorderSide(color: AppColors.glassLine)),
          icon: Badge(
              isLabelVisible: app.offers.isNotEmpty || app.events.isNotEmpty,
              smallSize: 8,
              backgroundColor: AppColors.accentInk,
              child: const Icon(AppIcons.bell_line, size: 22)),
          onPressed: () => showGlassSheet<void>(context,
              builder: (ctx) => SafeArea(
                      child: ListView(shrinkWrap: true, children: [
                    ListTile(
                        title: Text(isEn ? 'Latest offers & events' : 'آخر العروض والفعاليات',
                            style: Txt.title3)),
                    if (app.offers.isEmpty && app.events.isEmpty)
                      ListTile(title: Text(isEn ? 'No updates yet' : 'ماكو جديد حالياً')),
                    for (final item in [
                      ...app.offers.map((o) => (o.title, o.placeId)),
                      ...app.events.map((e) => (e.title, e.placeId))
                    ])
                      ListTile(
                          title: Text(item.$1),
                          subtitle: Text(app.placeById(item.$2)?.name ?? ''),
                          onTap: () {
                            Navigator.pop(ctx);
                            context.push('/place/${item.$2}');
                          })
                  ])))),
      trailing ??
          IconButton(
              tooltip: isEn ? 'Profile' : 'حسابي',
              onPressed: () => context.go('/account'),
              icon: app.profile == null
                  ? const Icon(Icons.account_circle_outlined, size: 32)
                  : Avatar(name: app.profile!.displayName))
    ]);
  }
}

class OutlyTitle extends StatelessWidget {
  const OutlyTitle(this.title, this.subtitle, {super.key, this.size = 34});
  final String title, subtitle;
  final double size;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          PositionedDirectional(
              bottom: 0,
              end: 6,
              child: CustomPaint(size: Size(size * 2.1, 8), painter: const _Arc())),
          Text(title, style: Txt.largeTitle.copyWith(fontSize: size, letterSpacing: isEn ? -.5 : null))
        ]),
        Text(subtitle, style: size < 34 ? Txt.footnote.copyWith(fontSize: 12) : Txt.footnote),
        const SizedBox(height: 12)
      ]);
}

/// Opens the assistant. It sits at the end of the search bars, where people already ask.
class AskButton extends StatelessWidget {
  const AskButton({super.key, this.compact = false});

  /// Only the star, for a bar that is already full.
  final bool compact;

  @override
  Widget build(BuildContext context) => Tappable(
      label: isEn ? 'Ask Outly' : 'اسأل Outly',
      onTap: () => context.push('/ask'),
      child: Container(
          height: 48,
          constraints: const BoxConstraints(minWidth: 48),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          child: Container(
              height: 36,
              width: compact ? 36 : null,
              alignment: compact ? Alignment.center : null,
              padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 13),
              decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(18)),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                const Spark(size: 15, color: lime),
                if (!compact) ...[
                  const SizedBox(width: 6),
                  Text(isEn ? 'Ask' : 'اسأل',
                      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                ]
              ]))));
}

/// Outly's sharp four-point star.
class Spark extends StatelessWidget {
  const Spark({super.key, required this.size, required this.color});
  final double size;
  final Color color;

  static Path path(Offset c, double w, double h) {
    final x = w / 2, y = h / 2, k = x * .16, l = y * .16;
    return Path()
      ..moveTo(c.dx, c.dy - y)
      ..quadraticBezierTo(c.dx + k, c.dy - l, c.dx + x, c.dy)
      ..quadraticBezierTo(c.dx + k, c.dy + l, c.dx, c.dy + y)
      ..quadraticBezierTo(c.dx - k, c.dy + l, c.dx - x, c.dy)
      ..quadraticBezierTo(c.dx - k, c.dy - l, c.dx, c.dy - y)
      ..close();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size * .92, size), painter: _SparkPainter(color));
}

class _SparkPainter extends CustomPainter {
  const _SparkPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawPath(Spark.path(size.center(Offset.zero), size.width, size.height), Paint()..color = color);
  @override
  bool shouldRepaint(_SparkPainter old) => old.color != color;
}

/// The lime pen stroke under a page title.
class _Arc extends CustomPainter {
  const _Arc();
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      Path()
        ..moveTo(0, size.height - 2)
        ..quadraticBezierTo(size.width * .5, -1, size.width, size.height - 3),
      Paint()
        ..color = lime
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.6);
  @override
  bool shouldRepaint(_Arc old) => false;
}
