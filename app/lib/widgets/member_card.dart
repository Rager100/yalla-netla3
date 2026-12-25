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
  const MemberCard(this.points, {super.key, this.wallet = false});
  final int points;
  final bool wallet;
  @override
  Widget build(BuildContext context) {
    final next = nextLevel(points);
    final current = levelFor(points);
    if (wallet) return _Wallet(points: points, current: current, next: next);
    return Material(
        type: MaterialType.transparency,
        child: Ink(
        decoration: glassBox(radius: 24, color: AppColors.accent),
        child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
            onTap: () => context.push('/account/wallet'),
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

/// The rewards page header: points beside the membership, then the way to the next level.
class _Wallet extends StatelessWidget {
  const _Wallet({required this.points, required this.current, required this.next});
  final int points;
  final Level current;
  final Level? next;

  @override
  Widget build(BuildContext context) {
    final big = MediaQuery.textScalerOf(context).scale(10) > 14;
    final balance = Container(
        constraints: const BoxConstraints(minHeight: 126),
        clipBehavior: Clip.antiAlias,
        decoration: glassBox(radius: 24, color: AppColors.accent),
        child: Stack(children: [
          const PositionedDirectional(
              end: -16, top: -10, child: Icon(Icons.auto_awesome, size: 92, color: Color(0x1fffffff))),
          Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(isEn ? 'YOUR POINTS' : 'رصيد النقاط', style: Txt.caption.copyWith(color: Colors.white)),
                FittedBox(
                    child: Text(formatCount(points),
                        style: Txt.largeTitle.copyWith(color: Colors.white, fontSize: 38))),
                Row(children: [
                  const Icon(Icons.toll_outlined, color: lime, size: 17),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(isEn ? 'Earned so far' : 'مجموع اللي جمعته',
                          style: Txt.caption.copyWith(color: Colors.white),
                          maxLines: 2))
                ]),
              ])),
        ]));
    final membership = Tappable(
        label: isEn ? 'Levels & benefits' : 'المستويات والمزايا',
        onTap: () => context.push('/account/levels'),
        child: Container(
            constraints: const BoxConstraints(minHeight: 126),
            padding: const EdgeInsets.all(16),
            decoration: glassBox(radius: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(isEn ? 'YOUR MEMBERSHIP' : 'عضويتك', style: Txt.caption)),
                Icon(Icons.workspace_premium_outlined, size: 26, color: AppColors.accentInk),
              ]),
              FittedBox(child: Text(current.title, style: Txt.title1.copyWith(fontSize: 24))),
              const SizedBox(height: 6),
              Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.accentTint, borderRadius: BorderRadius.circular(12)),
                  child: Text(isEn ? 'Current Tier' : 'مستواك الحالي',
                      style: Txt.caption.copyWith(color: AppColors.label))),
            ])));
    final n = next;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (big) ...[
        balance,
        const SizedBox(height: 10),
        membership
      ] else
        IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: balance),
          const SizedBox(width: 10),
          Expanded(child: membership),
        ])),
      const SizedBox(height: 10),
      Container(
          padding: const EdgeInsets.all(16),
          decoration: glassBox(radius: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                n == null
                    ? (isEn ? 'Progress complete' : 'التقدم كامل')
                    : (isEn ? 'Progress to ${n.title}' : 'التقدم لمستوى ${n.title}'),
                style: Txt.title3),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(
                  child: Text(
                      n == null
                          ? (isEn ? 'Highest level reached' : 'وصلت لأعلى مستوى')
                          : (isEn
                              ? 'Earn ${formatCount(n.min - points)} more points to reach it.'
                              : 'باقيلك ${formatCount(n.min - points)} نقطة وتوصله.'),
                      style: Txt.footnote)),
              if (n != null)
                Text('${formatCount(points)} / ${formatCount(n.min)}',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.label)),
            ]),
            const SizedBox(height: 10),
            LinearProgressIndicator(
                value: n == null ? 1 : (points / n.min).clamp(0, 1),
                backgroundColor: AppColors.fillStrong,
                color: AppColors.accentInk,
                minHeight: 9,
                borderRadius: BorderRadius.circular(6)),
          ])),
    ]);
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
