import 'package:yalla_netla3/widgets/app_motion.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/yalla_theme.dart';
import '../l10n/tr.dart';
import 'yalla_widgets.dart';

const lime = Color(0xffd3ef00);
BoxDecoration panel({Color? color, double radius = 16}) => BoxDecoration(
    color: color ?? AppColors.surface,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: AppColors.separator, width: .7),
    boxShadow: [BoxShadow(color: Color(0x140E0800), blurRadius: 9, offset: Offset(0, 3))]);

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
                fontSize: 34,
                fontStyle: FontStyle.italic,
                color: AppColors.isDark ? Colors.white : const Color(0xff071653))),
        Padding(
            padding: const EdgeInsets.only(bottom: 25),
            child: Icon(Icons.auto_awesome, size: 16, color: AppColors.accentInk)),
        if (beforeBell == null) const Spacer()
      ],
      if (beforeBell != null)
        Expanded(
            child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(fit: BoxFit.scaleDown, child: beforeBell!))),
      IconButton(
          tooltip: isEn ? 'Updates' : 'المستجدات',
          style: IconButton.styleFrom(backgroundColor: AppColors.surface),
          icon: const Icon(Icons.notifications_none_rounded),
          onPressed: () => showModalBottomSheet<void>(
              context: context,
              sheetAnimationStyle: sheetMotion(context),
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
  const OutlyTitle(this.title, this.subtitle, {super.key});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          PositionedDirectional(
              bottom: 3,
              end: 5,
              child: Transform.rotate(angle: -.05, child: Container(width: 76, height: 4, color: lime))),
          Text(title, style: Txt.largeTitle.copyWith(letterSpacing: -1))
        ]),
        Text(subtitle, style: Txt.footnote),
        const SizedBox(height: 12)
      ]);
}
