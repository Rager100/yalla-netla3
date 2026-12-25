import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../l10n/tr.dart';
import '../models/models.dart';
import '../theme/yalla_theme.dart';
import '../utils/logic.dart';
import 'glass_surface.dart';
import 'outly.dart';
import 'yalla_widgets.dart';

class MemberCard extends StatelessWidget {
  const MemberCard(this.points, {super.key});
  final int points;
  @override
  Widget build(BuildContext context) {
    final next = nextLevel(points);
    final current = levelFor(points);
    return Material(
        type: MaterialType.transparency,
        child: Ink(
        decoration: glassBox(radius: 24, color: AppColors.accent),
        child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
            onTap: () => context.go('/rewards'),
            child: Stack(children: [
              const PositionedDirectional(
                  end: -27, top: -32, child: Icon(Icons.auto_awesome, size: 166, color: Color(0x14ffffff))),
              Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.toll_outlined, color: lime, size: 18),
                      const SizedBox(width: 7),
                      Expanded(
                          child:
                              Text(isEn ? 'YOUR POINTS' : 'رصيد النقاط', style: Txt.footnote.copyWith(color: Colors.white))),
                      Text(isEn ? 'Rewards' : 'المكافآت',
                          style: Txt.footnote.copyWith(color: Colors.white)),
                      const Icon(Icons.chevron_right, color: Colors.white, size: 18)
                    ]),
                    Text(formatCount(points), style: Txt.largeTitle.copyWith(color: Colors.white, fontSize: 39)),
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.workspace_premium_outlined, color: lime, size: 23),
                      const SizedBox(width: 6),
                      Expanded(
                          child: Text(isEn ? 'Level · ${current.title}' : 'المستوى · ${current.title}',
                              style: Txt.headline.copyWith(color: Colors.white)))
                    ]),
                    const SizedBox(height: 14),
                    LinearProgressIndicator(
                        value: next == null ? 1 : (points / next.min).clamp(0, 1),
                        backgroundColor: Colors.white24,
                        color: lime,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(6)),
                    const SizedBox(height: 7),
                    Text(
                        next == null
                            ? (isEn ? 'Highest level reached' : 'وصلت لأعلى مستوى')
                            : (isEn
                                ? '${formatCount(next.min - points)} points to ${next.title}'
                                : 'باقيلك ${formatCount(next.min - points)} نقطة لمستوى ${next.title}'),
                        style: Txt.footnote.copyWith(color: Colors.white)),
                  ]))
            ])))));
  }
}

class MemberIdentity extends StatelessWidget {
  const MemberIdentity(this.profile, {super.key, required this.onEdit});
  final Profile profile;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: InkWell(
          onTap: onEdit,
          child: Row(children: [
            Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.accentInk, width: 2)),
                child: Avatar(name: profile.displayName, size: 62)),
            const SizedBox(width: 14),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(profile.displayName, style: Txt.title1, maxLines: 2, overflow: TextOverflow.ellipsis),
              Text(
                  isEn
                      ? 'Member since ${formatMonthYear(profile.createdAt)}'
                      : 'عضو من ${formatMonthYear(profile.createdAt)}',
                  style: Txt.footnote)
            ])),
            IconButton(
                tooltip: isEn ? 'Edit profile' : 'تعديل الملف',
                onPressed: onEdit,
                style: IconButton.styleFrom(
                    backgroundColor: AppColors.glass, side: BorderSide(color: AppColors.glassLine)),
                icon: Icon(Icons.edit_outlined, color: AppColors.accentInk, size: 19))
          ])));
}
