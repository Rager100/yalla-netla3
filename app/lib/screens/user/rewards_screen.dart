import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/l10n/tr.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/glass_surface.dart';
import 'package:yalla_netla3/widgets/invite_sheet.dart';
import 'package:yalla_netla3/widgets/outly.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

/// The Rewards tab, drawn from the owner's reference image: same order, sizes,
/// icons and colours. Do not restyle it. The numbers are the member's own, and
/// only things that really give points are listed.
class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final points = app.profile?.points ?? 0;
    final loading = app.signedIn && app.profile == null;
    final perks = _perks(context, app);
    final page = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12, 6, 12, 20 + MediaQuery.paddingOf(context).bottom),
        children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const OutlyHeader(),
                OutlyTitle(
                    isEn ? 'Rewards & Membership' : 'المكافآت والعضوية',
                    isEn
                        ? 'Earn points, unlock exclusive benefits, and get more from Outly.'
                        : 'اجمع نقاط، افتح مزايا خاصة، واستفاد أكثر ويا Outly.',
                    size: 28),
              ])),
          if (loading && app.profileError != null)
            ErrorRetry(message: app.profileError!, onRetry: app.refreshProfile)
          else if (loading)
            const Padding(padding: EdgeInsets.all(48), child: CupertinoActivityIndicator())
          else
            PointsSummary(points, member: app.signedIn),
          _Heading(isEn ? 'How to Earn Points' : 'شلون تجمع نقاط',
              action: isEn ? 'View All Ways' : 'كل الطرق', onTap: () => _showWays(context)),
          _Tiles(count: 4, gap: 8, minWidth: 82, children: [for (final w in _ways.take(4)) _WayCard(w)]),
          _Heading(isEn ? 'Redeem Your Points' : 'استفاد من نقاطك',
              action: isEn ? 'See All Rewards' : 'كل المكافآت', onTap: () => _showPerks(context, perks)),
          _Tiles(count: 3, gap: 7, minWidth: 108, children: [for (final p in perks.take(3)) _PerkCard(p)]),
          _Heading(isEn ? 'Membership Tiers' : 'مستويات العضوية',
              action: isEn ? 'Compare Benefits' : 'قارن المزايا', onTap: () => context.push('/rewards/levels')),
          _Tiles(count: 4, gap: 8, minWidth: 84, children: [
            for (var i = 0; i < levels.length; i++)
              _TierCard(i, current: app.profile != null && levelFor(points).min == levels[i].min)
          ]),
        ]);
    return ColoredBox(
        // The image's page is plain cream, without the glass pools of the other pages.
        color: AppColors.isDark ? Colors.transparent : AppColors.bg,
        child: SafeArea(
            bottom: false,
            child: !app.signedIn ? page : RefreshIndicator.adaptive(onRefresh: app.refreshProfile, child: page)));
  }
}

/// The image's card: warm white on cream, a hairline edge, a soft shadow.
BoxDecoration _card({double radius = 16, Color? line, Color? fill}) => AppColors.isDark
    ? glassBox(radius: radius, lifted: false).copyWith(border: line == null ? null : Border.all(color: line, width: 1.6))
    : BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: fill ?? const Color(0xfffef8f2),
        border: Border.all(color: line ?? const Color(0xffefe5db), width: line == null ? .8 : 1.6),
        boxShadow: const [BoxShadow(color: Color(0x123a2a1a), blurRadius: 7, offset: Offset(0, 3))]);

TextStyle _small(double size, {FontWeight? weight, Color? color}) => TextStyle(
    fontFamily: Txt.sans,
    fontFamilyFallback: Txt.sansArabic,
    fontSize: size,
    height: 1.25,
    letterSpacing: 0,
    fontWeight: weight,
    color: color ?? AppColors.label);

class _LimePill extends StatelessWidget {
  const _LimePill(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: AppColors.isDark ? const Color(0xffe4f58a) : const Color(0xffeef99f),
          borderRadius: BorderRadius.circular(20)),
      child: Text(text,
          maxLines: 1, style: _small(10.5, weight: FontWeight.w600, color: const Color(0xff111a10))));
}

// ─────────────────────────────────────────────── points, membership, progress

/// The two cards and the progress bar at the top of the page.
class PointsSummary extends StatelessWidget {
  const PointsSummary(this.points, {super.key, this.member = true});
  final int points;
  final bool member;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    final next = nextLevel(points);
    final caps = _small(10, weight: FontWeight.w600).copyWith(letterSpacing: isEn ? .9 : null);
    final balance = Tappable(
        label: isEn ? 'Your points: ${formatCount(points)}' : 'رصيد النقاط: ${formatCount(points)}',
        onTap: () => member ? context.push('/rewards/history') : requireSignIn(context),
        child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: dark
                        ? const [Color(0xff2f55db), Color(0xff1a3390)]
                        : const [Color(0xff0530b2), Color(0xff001a78)])),
            child: Stack(children: [
              const PositionedDirectional(
                  end: 0, top: 0, child: Spark(size: 58, color: Color(0x2bffffff))),
              Padding(
                  padding: const EdgeInsets.fromLTRB(15, 11, 15, 11),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(isEn ? 'YOUR POINTS' : 'رصيد النقاط', style: caps.copyWith(color: Colors.white)),
                    FittedBox(
                        child: Text(formatCount(points),
                            maxLines: 1,
                            style: Txt.largeTitle.copyWith(fontSize: 32, height: 1.2, color: Colors.white))),
                    const SizedBox(height: 2),
                    Row(children: [
                      const Icon(AppIcons.coins, color: lime, size: 18),
                      const SizedBox(width: 7),
                      Expanded(
                          child: Text(
                              member
                                  ? (isEn ? 'Available to redeem' : 'جاهزة تستفاد منها')
                                  : (isEn ? 'Sign in to start' : 'سجّل دخول وابدي'),
                              style: _small(11.5, color: Colors.white))),
                    ]),
                  ])),
            ])));
    final membership = Tappable(
        label: isEn ? 'Levels & benefits' : 'المستويات والمزايا',
        onTap: () => member ? context.push('/rewards/levels') : requireSignIn(context),
        child: Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            decoration: _card(),
            child: Row(children: [
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(isEn ? 'YOUR MEMBERSHIP' : 'عضويتك', maxLines: 1, style: caps)),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(levelFor(points).title,
                        maxLines: 1,
                        style: Txt.title1.copyWith(fontSize: 24, height: 1.5, color: AppColors.label))),
                const SizedBox(height: 2),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _LimePill(
                        member ? (isEn ? 'Current Tier' : 'مستواك الحالي') : (isEn ? 'Sign in' : 'سجّل دخول'))),
              ])),
              const SizedBox(width: 6),
              const _Medal(size: 44),
            ])));
    final big = MediaQuery.textScalerOf(context).scale(10) > 14;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (big) ...[
        balance,
        const SizedBox(height: 11),
        membership
      ] else
        IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: balance),
          const SizedBox(width: 11),
          Expanded(child: membership),
        ])),
      const SizedBox(height: 11),
      Container(
          padding: const EdgeInsets.fromLTRB(13, 9, 13, 12),
          decoration: _card(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                next == null
                    ? (isEn ? 'Progress complete' : 'التقدم كامل')
                    : (isEn ? 'Progress to ${next.title}' : 'التقدم لمستوى ${next.title}'),
                style: Txt.title3.copyWith(fontSize: 17)),
            Row(children: [
              Expanded(
                  child: next == null
                      ? Text(isEn ? 'Highest level reached.' : 'وصلت لأعلى مستوى.',
                          style: _small(12, color: AppColors.secondary))
                      : Text.rich(
                          TextSpan(children: [
                            TextSpan(text: isEn ? 'Earn ' : 'باقيلك '),
                            TextSpan(
                                text: formatCount(next.min - points),
                                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.label)),
                            TextSpan(
                                text: isEn ? ' more points to reach ${next.title}.' : ' نقطة وتوصل ${next.title}.'),
                          ]),
                          style: _small(12, color: AppColors.secondary))),
              if (next != null)
                Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: formatCount(points),
                          style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.label)),
                      TextSpan(text: ' / ${formatCount(next.min)}${isEn ? ' pts' : ''}'),
                    ]),
                    textDirection: TextDirection.ltr,
                    style: _small(12, color: AppColors.secondary)),
            ]),
            const SizedBox(height: 8),
            LinearProgressIndicator(
                value: next == null ? 1 : (points / next.min).clamp(0, 1),
                backgroundColor: dark ? AppColors.fillStrong : const Color(0xffe0dad4),
                color: AppColors.accentInk,
                minHeight: 9,
                borderRadius: BorderRadius.circular(6)),
          ])),
    ]);
  }
}

// ───────────────────────────────────────────────────────────── shared layout

class _Heading extends StatelessWidget {
  const _Heading(this.text, {required this.action, required this.onTap});
  final String text, action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsetsDirectional.only(start: 3, top: 1),
      child: Row(children: [
        Expanded(
            child: Semantics(
                header: true, child: Text(text, style: Txt.title3.copyWith(fontSize: 18, color: AppColors.label)))),
        Tappable(
            onTap: onTap,
            child: SizedBox(
                height: 44,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(action, style: _small(12, weight: FontWeight.w600, color: AppColors.accentInk)),
                  const SizedBox(width: 4),
                  Icon(AppIcons.arrow_right, size: 14, color: AppColors.accentInk),
                ]))),
      ]));
}

/// Equal cards that fill the width, as in the image. On a very narrow phone or
/// with large text they keep a readable width and the row scrolls instead.
class _Tiles extends StatelessWidget {
  const _Tiles({required this.count, required this.gap, required this.minWidth, required this.children});
  final int count;
  final double gap, minWidth;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
        final fit = (box.maxWidth - gap * (count - 1)) / count;
        final width = fit < minWidth * scale ? minWidth * scale : fit;
        final row = IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: gap, children: [
          for (final c in children) SizedBox(width: width, child: c),
        ]));
        return width > fit
            ? SingleChildScrollView(scrollDirection: Axis.horizontal, clipBehavior: Clip.none, child: row)
            : row;
      });
}

// ────────────────────────────────────────────────────────────── earn points

typedef _Way = ({IconData icon, String text, String how, int points, void Function(BuildContext) open});

/// Everything that gives points (see [Points] and the database triggers). The
/// first four are the image's cards; the rest are in the full list.
List<_Way> get _ways => [
      (
        icon: AppIcons.fork_knife,
        text: isEn ? 'Dine at\npartner venues' : 'اطلع لمطعم\nشريك',
        how: _bookingHow,
        points: Points.booking,
        open: (c) => c.push('/search?cat=restaurant')
      ),
      (
        icon: AppIcons.calendar_check,
        text: isEn ? 'Book activities\n(padel, cinema)' : 'احجز نشاط\n(بادل، سينما)',
        how: _bookingHow,
        points: Points.booking,
        open: (c) => c.push('/search?cat=entertainment')
      ),
      (
        icon: AppIcons.user_plus,
        text: isEn ? 'Invite friends\nto Outly' : 'اعزم ربعك\nعلى Outly',
        how: isEn
            ? 'When a friend joins with your code and earns their first points.'
            : 'من يسجّل صديقك بكودك ويجمع أول نقاطه.',
        points: Points.invite,
        open: showInviteSheet
      ),
      (
        icon: AppIcons.star_line,
        text: isEn ? 'Complete\nspecial offers' : 'استعمل\nالعروض الخاصة',
        how: isEn ? 'Show the offer code to the cashier.' : 'راوي كود العرض للكاشير.',
        points: Points.visit,
        open: (c) => _showPerks(c, _perks(c, c.read<AppState>()))
      ),
      (
        icon: AppIcons.review_line,
        text: isEn ? 'Review a place' : 'قيّم مكان',
        how: isEn ? 'Once for each place.' : 'مرة وحدة لكل مكان.',
        points: Points.review,
        open: _review
      ),
      (
        icon: AppIcons.image_line,
        text: isEn ? 'Add a photo' : 'ضيف صورة',
        how: isEn ? 'Together with your review.' : 'ويا التقييم.',
        points: Points.photo,
        open: _review
      ),
      (
        icon: AppIcons.video_line,
        text: isEn ? 'Add a video' : 'ضيف فيديو',
        how: isEn ? 'Together with your review.' : 'ويا التقييم.',
        points: Points.video,
        open: _review
      ),
    ];

String get _bookingHow => isEn
    ? 'Book in the app. You get them when the venue marks you as arrived. Booking opens at Explorer.'
    : 'احجز من التطبيق، وتاخذها من يأكد المكان إنك وصلت. الحجز يبدي من مستوى مستكشف.';

void _review(BuildContext context) => context.push('/review');

class _WayCard extends StatelessWidget {
  const _WayCard(this.way);
  final _Way way;

  @override
  Widget build(BuildContext context) => Tappable(
      onTap: () => way.open(context),
      child: Container(
          padding: const EdgeInsets.fromLTRB(3, 9, 3, 9),
          decoration: _card(),
          child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Icon(way.icon, size: 23, color: AppColors.label),
            const SizedBox(height: 5),
            Text(way.text, textAlign: TextAlign.center, style: _small(11)),
            const SizedBox(height: 6),
            _LimePill(isEn ? '+${way.points} points' : '${plusPoints(way.points)} نقطة'),
          ])));
}

void _showWays(BuildContext context) => showGlassSheet<void>(context,
    builder: (ctx) => SafeArea(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 12), children: [
          ListTile(title: Text(isEn ? 'All Ways to Earn' : 'كل طرق جمع النقاط', style: Txt.title3)),
          for (final w in _ways)
            ListTile(
                leading: Icon(w.icon, color: AppColors.accentInk),
                title: Text(w.text.replaceAll('\n', ' '), style: Txt.callout),
                subtitle: Text(w.how, style: Txt.footnote),
                trailing: _LimePill(isEn ? '+${w.points} points' : '${plusPoints(w.points)} نقطة'),
                onTap: () {
                  Navigator.pop(ctx);
                  w.open(context);
                }),
        ])));

// ─────────────────────────────────────────────────────────────────── redeem

typedef _Perk = ({IconData icon, String title, int points, Widget photo, Color? tint, VoidCallback open});

/// The venues' live offers first, then what each level opens.
List<_Perk> _perks(BuildContext context, AppState app) => [
      for (final Offer o in app.offers)
        if (app.placeById(o.placeId) case final p?)
          (
            icon: AppIcons.ticket_line,
            title: o.title,
            points: o.minPoints,
            photo: PlaceImage(url: p.photos.firstOrNull, fallback: p.color),
            tint: null,
            open: () => context.push('/place/${o.placeId}')
          ),
      for (final (level, icon, file, tint, title) in [
        (1, AppIcons.ticket_line, 'cafe', 0xff231a14, isEn ? '10% Off at\nSelected Places' : 'خصم 10%\nبأماكن مختارة'),
        (3, AppIcons.racquet, 'padel', 0xff0a2348, isEn ? 'Invites to\nNew Openings' : 'دعوات\nالافتتاحات'),
        (2, AppIcons.calendar_check, 'table', 0xff24160d, isEn ? '15% Off & Early\nBooking Access' : 'خصم 15%\nوحجز أولوية'),
      ])
        (
          icon: icon,
          title: title,
          points: levels[level].min,
          photo: Image.asset('assets/perks/$file.webp', fit: BoxFit.cover),
          tint: Color(tint),
          open: () => context.push('/rewards/levels')
        ),
    ];

String _cost(int points) => points == 0
    ? (isEn ? 'For everyone' : 'للكل')
    : (isEn ? '${formatCount(points)} pts' : '${formatCount(points)} نقطة');

class _PerkCard extends StatelessWidget {
  const _PerkCard(this.perk);
  final _Perk perk;

  @override
  Widget build(BuildContext context) => Tappable(
      label: '${perk.title.replaceAll('\n', ' ')}، ${_cost(perk.points)}',
      onTap: perk.open,
      child: Container(
          constraints: BoxConstraints(minHeight: 128 * MediaQuery.textScalerOf(context).scale(10) / 10),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: perk.tint),
          child: Stack(children: [
            // Our own pictures keep their subject above the words and melt into their colour below.
            if (perk.tint case final tint?)
              Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: AspectRatio(
                      aspectRatio: 1.7,
                      child: ShaderMask(
                          blendMode: BlendMode.srcATop,
                          shaderCallback: (r) => LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [.7, .96],
                              colors: [tint.withValues(alpha: 0), tint]).createShader(r),
                          child: perk.photo)))
            else ...[
              Positioned.fill(child: perk.photo),
              const Positioned.fill(
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [.3, .72, 1],
                              colors: [Color(0x00000000), Color(0x99000000), Color(0xcc000000)])))),
            ],
            Positioned(
                top: 7,
                left: 9, // the subject of every picture is on the right
                child: Transform.rotate(
                    angle: perk.icon == AppIcons.ticket_line ? -.35 : 0,
                    child: Icon(perk.icon, size: 21, color: Colors.white))),
            Positioned.fill(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(9, 32, 7, 7),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                              child: Text(perk.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Txt.name.copyWith(fontSize: 13.5, height: 1.2, color: Colors.white))),
                          const SizedBox(height: 6),
                          Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                  color: const Color(0xfffff1dd), borderRadius: BorderRadius.circular(20)),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                const Icon(AppIcons.coins, size: 13, color: Colors.black),
                                const SizedBox(width: 4),
                                Flexible(
                                    child: Text(_cost(perk.points),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: _small(10.5, weight: FontWeight.w600, color: Colors.black))),
                              ])),
                        ]))),
          ])));
}

void _showPerks(BuildContext context, List<_Perk> perks) => showGlassSheet<void>(context,
    builder: (ctx) => SafeArea(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 12), children: [
          ListTile(title: Text(isEn ? 'All Rewards' : 'كل المكافآت', style: Txt.title3)),
          for (final p in perks)
            ListTile(
                leading: ClipRRect(
                    borderRadius: BorderRadius.circular(12), child: SizedBox.square(dimension: 48, child: p.photo)),
                title: Text(p.title.replaceAll('\n', ' '), style: Txt.callout),
                trailing: _LimePill(_cost(p.points)),
                onTap: () {
                  Navigator.pop(ctx);
                  p.open();
                }),
        ])));

// ──────────────────────────────────────────────────────────────────── tiers

class _TierCard extends StatelessWidget {
  const _TierCard(this.index, {required this.current});
  final int index;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final (text, gives) = isEn
        ? const [
            ('Get started with Outly rewards.', 'Earn points'),
            ('More rewards and partner perks.', 'All Member benefits\n+ extra rewards'),
            ('Elevated perks and priority access.', 'All Explorer benefits\n+ early access'),
            ('The full Outly experience with premium privileges.', 'All Pro benefits\n+ VIP experiences'),
          ][index]
        : const [
            ('بداية المكافآت\nويا Outly.', 'تجمع نقاط'),
            ('مكافآت أكثر\nوعروض الشركاء.', 'كل مزايا العضو\n+ مكافآت أكثر'),
            ('مزايا أعلى\nوأولوية بالحجز.', 'كل مزايا المستكشف\n+ حجز أولوية'),
            ('تجربة Outly الكاملة\nبمزايا خاصة.', 'كل مزايا الخبير\n+ دعوات خاصة'),
          ][index];
    final ink = AppColors.label;
    return Tappable(
        label: levels[index].title,
        selected: current,
        onTap: () => context.push('/rewards/levels'),
        child: Container(
            decoration: current ? _card(line: const Color(0xffcfe63a), fill: const Color(0xfffdfbe8)) : _card(),
            child: Stack(children: [
              Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 6, 9),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                        height: 24,
                        child: switch (index) {
                          0 => Icon(AppIcons.star_four, size: 22, color: ink),
                          1 => const _Medal(size: 23),
                          2 => CustomPaint(size: const Size(25, 20), painter: _Crown(ink)),
                          _ => CustomPaint(size: const Size(25, 22), painter: _Laurel(ink)),
                        }),
                    const SizedBox(height: 3),
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(levels[index].title.replaceAll('Outly', '').trim(), style: Txt.name.copyWith(fontSize: 15, color: ink))),
                    const SizedBox(height: 1),
                    Text(text, style: _small(9.8)),
                    const Spacer(),
                    Divider(height: 13, thickness: .8, color: AppColors.separator),
                    // Same height on every card, so the four lines above stay level.
                    ConstrainedBox(
                        constraints: BoxConstraints(
                            minHeight: MediaQuery.textScalerOf(context).scale(9.5) * 1.25 * (isEn ? 4 : 3)),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(AppIcons.check_circle, size: 12, color: ink),
                          const SizedBox(width: 4),
                          Expanded(child: Text(gives, style: _small(9.5))),
                        ])),
                  ])),
              if (current)
                PositionedDirectional(
                    top: 5,
                    end: 5,
                    child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration:
                            BoxDecoration(color: const Color(0xffeef99f), borderRadius: BorderRadius.circular(20)),
                        child: Text(isEn ? 'Current' : 'الحالي',
                            style: _small(9.5, weight: FontWeight.w600, color: const Color(0xff111a10))))),
            ])));
  }
}

/// The membership medal: a ringed star on a lime disc over a ribbon.
class _Medal extends StatelessWidget {
  const _Medal({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(size * .76, size),
      painter: _MedalPainter(AppColors.isDark ? Colors.white : const Color(0xff0b1533)));
}

class _MedalPainter extends CustomPainter {
  const _MedalPainter(this.ink);
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, r = w * .46;
    final c = Offset(w / 2, r + h * .02);
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * .045
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
        Path()
          ..moveTo(w * .2, c.dy + r * .78)
          ..lineTo(w * .2, h * .97)
          ..lineTo(w * .5, h * .83)
          ..lineTo(w * .8, h * .97)
          ..lineTo(w * .8, c.dy + r * .78),
        line);
    canvas.drawCircle(c, r * .84, Paint()..color = const Color(0xffe6f77f));
    canvas.drawCircle(c, r, line);
    canvas.drawPath(Spark.path(c, r * .84, r * .84),
        Paint()..color = const Color(0xff0b1533));
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.ink != ink;
}

/// A plain three-point crown.
class _Crown extends CustomPainter {
  const _Crown(this.ink);
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawPath(
        Path()
          ..moveTo(w * .19, h * .95)
          ..lineTo(w * .05, h * .22)
          ..lineTo(w * .31, h * .5)
          ..lineTo(w * .5, h * .06)
          ..lineTo(w * .69, h * .5)
          ..lineTo(w * .95, h * .22)
          ..lineTo(w * .81, h * .95)
          ..close(),
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(_Crown old) => old.ink != ink;
}

/// Two laurel branches, open at the top.
class _Laurel extends CustomPainter {
  const _Laurel(this.ink);
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = ink;
    final w = size.width, h = size.height;
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(w / 2, 0);
      canvas.scale(side, 1);
      // Leaves in pairs along a curve from the bottom middle to the top edge.
      for (final (x, y, turn) in const [
        (.10, .93, 1.9),
        (.25, .86, 1.2),
        (.20, .70, 2.6),
        (.38, .70, .75),
        (.29, .52, 2.9),
        (.45, .49, .35),
        (.33, .32, 3.3),
        (.46, .27, 0.0),
        (.36, .10, -.5),
      ]) {
        canvas.save();
        canvas.translate(w * x, h * y);
        canvas.rotate(turn);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: w * .095, height: h * .2), paint);
        canvas.restore();
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Laurel old) => old.ink != ink;
}
