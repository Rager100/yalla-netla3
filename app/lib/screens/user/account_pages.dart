import 'package:yalla_netla3/widgets/moderation.dart';
import 'package:yalla_netla3/widgets/member_card.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:yalla_netla3/widgets/outly.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';
import 'package:yalla_netla3/widgets/glass_surface.dart';

// The pages behind حسابي. Each one is pushed inside the account tab:
// the tab bar stays, the back button reads «حسابي», swipe from the edge goes back.

String get _back => tr('حسابي');

/// A personal page opened by a guest (or right after signing out on it).
class _NeedsAccount extends StatelessWidget {
  const _NeedsAccount();

  @override
  Widget build(BuildContext context) =>
      SignInPrompt(title: tr('سجّل دخول'), message: tr('هالصفحة إلك إنت، فتحتاج حساب حتى تشوفها.'));
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.all(32), child: CupertinoActivityIndicator());
}

/// A list row whose text may wrap (CupertinoListTile keeps titles to one line).
class _Row extends StatelessWidget {
  const _Row({required this.title, this.subtitle, this.leading, this.trailing, this.onTap, this.label});

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final lead = leading;
    final sub = subtitle;
    final trail = trailing;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            if (lead != null) ...[lead, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DefaultTextStyle.merge(style: Txt.body.copyWith(color: AppColors.label), child: title),
                  if (sub != null) ...[const SizedBox(height: 2), DefaultTextStyle.merge(style: Txt.footnote, child: sub)],
                ],
              ),
            ),
            if (trail != null) ...[const SizedBox(width: 10), trail],
          ],
        ),
      ),
    );
    final tap = onTap;
    return tap == null ? row : Tappable(label: label, onTap: tap, child: row);
  }
}

/// A plain text button for a row (إلغاء، إلغاء المتابعة): 44pt tall.
class _RowAction extends StatelessWidget {
  const _RowAction({required this.text, required this.onTap, this.danger = false});
  final String text;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) => Tappable(
        label: text,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: danger ? AppColors.danger : AppColors.accentInk,
              ),
            ),
          ),
        ),
      );
}

Widget _section({Widget? header, Widget? footer, required List<Widget> children}) => CupertinoListSection.insetGrouped(
      backgroundColor: Colors.transparent,
      separatorColor: AppColors.separator,
      decoration: glassBox(),
      header: header,
      footer: footer,
      children: children,
    );

void _copyCode(BuildContext context, String code) {
  Clipboard.setData(ClipboardData(text: code));
  HapticFeedback.selectionClick();
  toast(context, tr('نسخنا كودك، دزّه لربعك'));
}

// ─────────────────────────────────────────────────────────────── profile

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.profile;
    final code = p?.friendCode;
    return InlinePage(
      title: isEn ? 'Edit profile' : 'تعديل الملف الشخصي',
      previousTitle: _back,
      onRefresh: app.signedIn ? app.refreshProfile : null,
      children: [
        if (!app.signedIn)
          const _NeedsAccount()
        else if (p == null)
          const _Loading()
        else ...[
          Material(
              type: MaterialType.transparency,
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    MemberIdentity(p, onEdit: () => _editName(context, p.displayName)),
                    Text(
                        isEn ? 'Your name appears on reviews and friend rankings.' : 'اسمك يبين ويا تقييماتك وبترتيب الربع.',
                        style: Txt.footnote),
                    const SizedBox(height: 18),
                    if (code != null) ...[
                      Container(
                          decoration: panel(),
                          child: Material(
                              type: MaterialType.transparency,
                              child: ListTile(
                                  leading: Icon(Icons.people_outline, color: AppColors.accentInk),
                                  title: Text(isEn ? 'Friend code' : 'كود الصداقة'),
                                  subtitle: Text(code, textDirection: TextDirection.ltr, style: Txt.headline),
                                  trailing: const Icon(Icons.copy_outlined, size: 20),
                                  onTap: () => _copyCode(context, code)))),
                      const SizedBox(height: 16)
                    ],
                    MemberCard(p.points),
                    TextButton(
                        onPressed: () => context.push('/account/levels'),
                        child: Text(isEn ? 'Levels & benefits' : 'المستويات والمزايا'))
                  ]))),
        ],
      ],
    );
  }

  Future<void> _editName(BuildContext context, String current) async {
    final ctrl = TextEditingController(text: current);
    final name = await showAppSheet<String>(
      context,
      title: tr('الاسم'),
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(controller: ctrl, maxLength: 40, autofocus: true, decoration: InputDecoration(hintText: tr('اسمك'))),
          const SizedBox(height: 8),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: Text(tr('احفظ'))),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty || name == current || !context.mounted) return;
    try {
      await repoOf(context).updateProfile(displayName: name);
      if (context.mounted) await context.read<AppState>().refreshProfile();
      if (context.mounted) toast(context, tr('تغيّر اسمك'));
    } catch (e) {
      if (context.mounted) toastError(context, e);
    }
  }
}

/// Small green label: the member level, «مستواك».
class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: AppColors.accentTint, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.accentInk)),
      );
}

// ─────────────────────────────────────────────────────────────── points

/// The Rewards tab. Guests see how points work; only the balance and history need an account.
class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  Future<List<PointsEntry>>? _history;
  String? _viewer;
  int? _points;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = context.watch<AppState>();
    final viewer = app.viewerId;
    // The tab stays open in the background: new points mean new history.
    if (_viewer != viewer || _points != app.profile?.points) {
      _viewer = viewer;
      _points = app.profile?.points;
      _history = viewer != null ? repoOf(context).pointsHistory() : null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final points = app.profile?.points ?? 0;
    final now = DateTime.now();
    final member = app.profile != null;
    final page = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(top: 6, bottom: 28 + MediaQuery.paddingOf(context).bottom),
        children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const OutlyHeader(),
                OutlyTitle(isEn ? 'Rewards & Membership' : 'المكافآت والعضوية',
                    isEn ? 'Earn points and unlock benefits with Outly.' : 'اجمع نقاط وافتح مزايا جديدة ويا Outly.'),
                if (member) MemberCard(points, wallet: true),
              ])),
          if (!app.signedIn)
            SignInPrompt(
                title: isEn ? 'Start collecting points' : 'ابدي اجمع نقاط',
                message: isEn
                    ? 'Create an account and every review, photo and visit earns you points.'
                    : 'سوّي حساب، وكل تقييم وصورة وزيارة تنطيك نقاط.')
          else if (!member)
            app.profileError == null
                ? const _Loading()
                : ErrorRetry(message: app.profileError!, onRetry: app.refreshProfile),
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _title(isEn ? 'How to Earn Points' : tr('شلون تجمع نقاط'),
                        action: isEn ? 'Review a place →' : 'قيّم مكان ←', onTap: () => context.push('/review')),
                    LayoutBuilder(builder: (context, box) {
                      final w = ((box.maxWidth - 24) / 4).clamp(84.0, 150.0);
                      return SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          child: IntrinsicHeight(
                              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
                            for (final (what, n, icon) in [
                              (tr('تقييم مكان'), Points.review, Icons.star_outline),
                              (tr('صورة ويا التقييم'), Points.photo, Icons.photo_outlined),
                              (tr('فيديو ويا التقييم'), Points.video, Icons.videocam_outlined),
                              (tr('زيارة بكود عرض'), Points.visit, Icons.qr_code)
                            ])
                              Container(
                                  width: w,
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                                  decoration: glassBox(radius: 18, lifted: false),
                                  child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                                    Icon(icon, size: 24),
                                    Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 6),
                                        child: Text(what,
                                            style: Txt.caption.copyWith(color: AppColors.label),
                                            textAlign: TextAlign.center,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis)),
                                    Container(
                                        decoration: BoxDecoration(
                                            color: AppColors.accentTint, borderRadius: BorderRadius.circular(15)),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                        child: Text(plusPoints(n),
                                            style: Txt.caption
                                                .copyWith(color: AppColors.label, fontWeight: FontWeight.w700)))
                                  ]))
                          ])));
                    }),
                    if (app.offers.isNotEmpty) ...[
                      _title(isEn ? 'Member Offers' : 'عروض الأعضاء'),
                      SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          child: Row(spacing: 10, children: [
                            for (final o in app.offers)
                              if (app.placeById(o.placeId) case final p?)
                                _PerkCard(
                                    photo: PlaceImage(url: p.photos.firstOrNull, fallback: p.color),
                                    title: o.title,
                                    points: o.minPoints,
                                    onTap: () => context.push('/place/${o.placeId}')),
                          ])),
                    ],
                    _title(isEn ? 'What Your Points Unlock' : 'شنو تفتحلك النقاط',
                        action: isEn ? 'All benefits →' : 'كل المزايا ←',
                        onTap: () => context.push('/rewards/levels')),
                    SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        child: Row(spacing: 10, children: [
                          for (final (l, img) in [
                            (levels[1], 'cafe'),
                            (levels[2], 'table'),
                            (levels[3], 'padel')
                          ])
                            _PerkCard(
                                photo: Image.asset('assets/perks/$img.webp', fit: BoxFit.cover),
                                title: l.perk,
                                points: l.min,
                                open: member && points >= l.min,
                                onTap: () => context.push('/rewards/levels')),
                        ])),
                    _title(isEn ? 'Membership Tiers' : 'مستويات العضوية',
                        action: isEn ? 'Compare →' : 'قارن ←', onTap: () => context.push('/rewards/levels')),
                    SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        child: IntrinsicHeight(
                            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: [
                          for (final (l, icon) in [
                            (levels[0], Icons.auto_awesome_outlined),
                            (levels[1], Icons.workspace_premium_outlined),
                            (levels[2], Icons.diamond_outlined),
                            (levels[3], Icons.military_tech_outlined)
                          ])
                            Tappable(
                                label: l.title,
                                selected: member && l.min == levelFor(points).min,
                                onTap: () => context.push('/rewards/levels'),
                                child: Container(
                                    width: 128,
                                    padding: const EdgeInsets.all(12),
                                    decoration: glassBox(radius: 20, lifted: false).copyWith(
                                        border: member && l.min == levelFor(points).min
                                            ? Border.all(color: lime, width: 2)
                                            : null),
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Row(children: [
                                        Icon(icon, size: 24, color: AppColors.accentInk),
                                        const SizedBox(width: 6),
                                        if (member && l.min == levelFor(points).min)
                                          Expanded(
                                              child: Align(
                                                  alignment: AlignmentDirectional.centerEnd,
                                                  child: FittedBox(
                                                      child: Container(
                                                          padding: const EdgeInsets.symmetric(
                                                              horizontal: 7, vertical: 2),
                                                          decoration: BoxDecoration(
                                                              color: AppColors.accentTint,
                                                              borderRadius: BorderRadius.circular(10)),
                                                          child: Text(isEn ? 'Current' : 'الحالي',
                                                              style: Txt.caption.copyWith(
                                                                  fontSize: 11, color: AppColors.label)))))),
                                      ]),
                                      const SizedBox(height: 6),
                                      Text(l.title, style: Txt.title3.copyWith(fontSize: 17)),
                                      const SizedBox(height: 2),
                                      Text(l.perk, style: Txt.caption),
                                      const Spacer(),
                                      Divider(height: 16, color: AppColors.separator),
                                      Text(l.min == 0 ? tr('البداية') : trf('من {0} نقطة', [formatCount(l.min)]),
                                          style: Txt.caption.copyWith(color: AppColors.label)),
                                    ])))
                        ])))
                  ])),
          if (app.signedIn) FutureBuilder<List<PointsEntry>>(
            key: ValueKey(_viewer),
            future: _history,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const _Loading();
              if (snap.hasError) {
                return ErrorRetry(
                  message: friendlyError(snap.error!),
                  onRetry: () => setState(() => _history = repoOf(context).pointsHistory()),
                );
              }
              final list = snap.data ?? const <PointsEntry>[];
              return _section(
                header: Text(tr('آخر الحركات'), style: Txt.title3),
                children: [
                  if (list.isEmpty)
                    EmptyNote(tr('ماكو حركات بعد. اكتب أول تقييم وخذ 20 نقطة!'), icon: AppIcons.star)
                  else
                    for (final e in list)
                      CupertinoListTile(
                        title: Text(pointsReasonLabel(e.reason)),
                        subtitle: Text(relativeDay(e.createdAt, now)),
                        trailing: Text(
                          plusPoints(e.amount),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.accentInk),
                        ),
                      ),
                ],
              );
            },
          ),
        ]);
    return Scaffold(
        body: SafeArea(
            bottom: false,
            child: !app.signedIn
                ? page
                : RefreshIndicator.adaptive(
                    onRefresh: () async {
                      final f = repoOf(context).pointsHistory();
                      setState(() => _history = f);
                      await Future.wait([app.refreshProfile(), f]);
                    },
                    child: page)));
  }
}

Widget _title(String text, {String? action, VoidCallback? onTap}) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Row(children: [
      Expanded(child: Text(text, style: Txt.title3)),
      if (action != null)
        TextButton(
            onPressed: onTap, child: Text(action, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
    ]));

/// A benefit or a live offer on a photo, with the points it opens at.
class _PerkCard extends StatelessWidget {
  const _PerkCard({required this.photo, required this.title, required this.points, required this.onTap, this.open = false});
  final Widget photo;
  final String title;
  final int points;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tappable(
      label: title,
      onTap: onTap,
      child: Container(
          width: 156,
          height: 164,
          clipBehavior: Clip.antiAlias,
          decoration: glassBox(radius: 22),
          child: Stack(fit: StackFit.expand, children: [
            photo,
            const DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [.2, .95],
                        colors: [Color(0x00000000), Color(0xE6000000)]))),
            Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: Txt.title3.copyWith(color: Colors.white, fontSize: 16, height: 1.25),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 8),
                      Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                              color: open ? const Color(0xFFE5F87A) : const Color(0xF2FCF4EC),
                              borderRadius: BorderRadius.circular(14)),
                          child: Row(mainAxisSize: MainAxisSize.min, spacing: 5, children: [
                            Icon(open ? Icons.check_circle : Icons.toll_outlined, size: 14, color: Colors.black),
                            Flexible(
                                child: Text(
                                    open
                                        ? (isEn ? 'Unlocked' : 'مفتوحة إلك')
                                        : points == 0
                                            ? tr('لكل الأعضاء')
                                            : trf('من {0} نقطة', [formatCount(points)]),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.black))),
                          ])),
                    ])),
          ])));
}

class LevelsScreen extends StatelessWidget {
  const LevelsScreen({super.key, this.fromRewards = false});

  /// Opened from the Rewards tab, so back returns there and not to the account.
  final bool fromRewards;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final points = app.profile?.points ?? 0;
    final current = levelFor(points);
    final next = nextLevel(points);
    final String note;
    if (!app.signedIn) {
      note = tr('اجمع نقاط من التقييمات والزيارات، وكل ما تطلع مستوى تفتح مزايا جديدة.');
    } else if (next == null) {
      note = tr('وصلت لأعلى مستوى. شكراً إلك!');
    } else {
      note = trf('عندك {0} نقطة. باقيلك {1} لمستوى «{2}».',
          [(formatCount(points)), (formatCount(next.min - points)), (next.title)]);
    }
    return InlinePage(
      title: tr('المستويات والمزايا'),
      previousTitle: fromRewards ? (isEn ? 'Rewards' : 'المكافآت') : _back,
      children: [
        _section(
          footer: Text(note),
          children: [
            for (final l in levels)
              _Row(
                leading: Icon(
                  app.signedIn && l.min <= points ? AppIcons.checkmark_circle_fill : AppIcons.circle,
                  size: 24,
                  color: app.signedIn && l.min <= points ? AppColors.accentInk : AppColors.chevron,
                ),
                title: Row(
                  children: [
                    Flexible(child: Text(l.title, style: const TextStyle(fontWeight: FontWeight.w600))),
                    if (app.signedIn && l == current) ...[
                      const SizedBox(width: 8),
                      _Pill(tr('مستواك')),
                    ],
                  ],
                ),
                subtitle: Text(l.perk),
                trailing: Text(l.min == 0 ? tr('البداية') : trf('{0} نقطة', [(formatCount(l.min))]), style: Txt.footnote),
              ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────── bookings

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  Future<List<Booking>>? _future;
  String? _viewer;
  int? _bookingRevision;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = context.watch<AppState>();
    final viewer = app.viewerId;
    if (_viewer != viewer || _bookingRevision != app.bookingRevision) {
      _bookingRevision = app.bookingRevision;
      _viewer = viewer;
      _future = viewer != null ? repoOf(context).myBookings() : null;
    }
  }

  void _reload() => setState(() => _future = repoOf(context).myBookings());

  Future<void> _cancel(Booking b) async {
    if (!await confirmDestructive(context,
        title: trf('تلغي حجزك بـ{0}؟', [(b.placeName ?? tr('المكان'))]), action: tr('إلغاء الحجز'))) return;
    if (!mounted) return;
    try {
      final app = context.read<AppState>();
      await repoOf(context).setBookingStatus(b.id, BookingStatus.cancelled);
      app.bookingsChanged();
      if (!mounted) return;
      toast(context, tr('انلغى الحجز'));
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return InlinePage(
      title: tr('حجوزاتي'),
      previousTitle: _back,
      onRefresh: app.signedIn
          ? () async {
              final f = repoOf(context).myBookings();
              setState(() => _future = f);
              await f;
            }
          : null,
      children: [
        if (!app.signedIn)
          const _NeedsAccount()
        else
          FutureBuilder<List<Booking>>(
            key: ValueKey(_viewer),
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const _Loading();
              if (snap.hasError) return ErrorRetry(message: friendlyError(snap.error!), onRetry: _reload);
              final list = snap.data ?? const <Booking>[];
              if (list.isEmpty) {
                return _section(children: [
                  EmptyNote(isEn ? 'Book a table at participating venues.' : 'ماكو حجوزات بعد. تگدر تحجز من صفحة الأماكن المشتركة بالحجز.', icon: AppIcons.ticket),
                  _Row(
                    title:
                        Text(tr('دوّر على مكان'), style: TextStyle(color: AppColors.accentInk, fontWeight: FontWeight.w600)),
                    onTap: () => context.go('/'),
                  ),
                ]);
              }
              final today = dateOnly(baghdadNow());
              bool active(Booking b) => b.status != BookingStatus.cancelled && !b.date.isBefore(today);
              int byTime(Booking a, Booking b) {
                final d = a.date.compareTo(b.date);
                return d != 0 ? d : a.time.compareTo(b.time);
              }

              final upcoming = list.where(active).toList()..sort(byTime);
              final past = list.where((b) => !active(b)).toList()..sort((a, b) => byTime(b, a));
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (upcoming.isNotEmpty)
                    _section(
                      header: Text(tr('الجاية'), style: Txt.title3),
                      children: [for (final b in upcoming) _bookingRow(b, cancellable: true)],
                    ),
                  if (past.isNotEmpty)
                    _section(
                      header: Text(tr('السابقة والملغية'), style: Txt.title3),
                      children: [for (final b in past) _bookingRow(b)],
                    ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _bookingRow(Booking b, {bool cancellable = false}) => _Row(
        label: b.placeName,
        onTap: context.read<AppState>().placeById(b.placeId) == null ? null : () => context.push('/place/${b.placeId}'),
        title: Text(b.placeName ?? tr('مكان'), style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(trf('{0} · {1} · {2} أشخاص', [(formatDate(b.date)), (formatTime12(b.time)), (b.people)])),
            const SizedBox(height: 6),
            StatusPill(status: b.status),
          ],
        ),
        trailing: cancellable ? _RowAction(text: tr('إلغاء'), danger: true, onTap: () => _cancel(b)) : null,
      );
}

// ─────────────────────────────────────────────────────────────── reviews

class MyReviewsScreen extends StatefulWidget {
  const MyReviewsScreen({super.key});

  @override
  State<MyReviewsScreen> createState() => _MyReviewsScreenState();
}

class _MyReviewsScreenState extends State<MyReviewsScreen> {
  Future<List<Review>>? _future;
  String? _viewer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final viewer = context.watch<AppState>().viewerId;
    if (_viewer != viewer) {
      _viewer = viewer;
      _future = viewer != null ? repoOf(context).myReviews() : null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final now = DateTime.now();
    return InlinePage(
      title: tr('تقييماتي'),
      previousTitle: _back,
      onRefresh: app.signedIn
          ? () async {
              final f = repoOf(context).myReviews();
              setState(() => _future = f);
              await f;
            }
          : null,
      children: [
        if (!app.signedIn)
          const _NeedsAccount()
        else
          FutureBuilder<List<Review>>(
            key: ValueKey(_viewer),
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const _Loading();
              if (snap.hasError) {
                return ErrorRetry(
                  message: friendlyError(snap.error!),
                  onRetry: () => setState(() => _future = repoOf(context).myReviews()),
                );
              }
              final list = snap.data ?? const <Review>[];
              if (list.isEmpty) {
                return _section(children: [
                  EmptyNote(trf('بعدك ما قيّمت أي مكان. كل تقييم ينطيك {0} نقطة.', [(Points.review)]), icon: AppIcons.star),
                  _Row(
                    title: Text(tr('اكتب أول تقييم'),
                        style: TextStyle(color: AppColors.accentInk, fontWeight: FontWeight.w600)),
                    onTap: () => context.push('/review'),
                  ),
                ]);
              }
              return _section(
                header: Text(trf('{0} تقييم', [(formatCount(list.length))]), style: Txt.title3),
                children: [
                  for (final r in list)
                    Builder(builder: (context) {
                      final place = app.placeById(r.placeId);
                      return _Row(
                        label: place?.name,
                        onTap: place == null ? null : () => context.push('/place/${place.id}'),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(place?.name ?? tr('مكان'), style: const TextStyle(fontWeight: FontWeight.w600)),
                            ),
                            if (r.verified) ...[const SizedBox(width: 6), const VerifiedBadge()],
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Semantics(
                              label: trf('{0} من 5', [(r.rating)]),
                              excludeSemantics: true,
                              child: Stars(value: r.rating.toDouble(), size: 12),
                            ),
                            if (r.body.trim().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(r.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.subhead),
                            ],
                            const SizedBox(height: 4),
                            Text(relativeDay(r.createdAt, now)),
                          ],
                        ),
                        trailing: place == null ? null : Icon(AppIcons.chevron_forward, size: 17, color: AppColors.chevron),
                      );
                    }),
                ],
              );
            },
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────── friends

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  Future<List<Friend>>? _future;
  String? _viewer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final viewer = context.watch<AppState>().viewerId;
    if (_viewer != viewer) {
      _viewer = viewer;
      _future = viewer != null ? repoOf(context).following() : null;
    }
  }

  void _reload() => setState(() => _future = repoOf(context).following());

  Future<void> _add() async {
    final ok = await showAddFriendSheet(context);
    if (ok != true || !mounted) return;
    toast(context, tr('صرتوا ربع'));
    _reload();
  }

  Future<void> _unfollow(Friend f) async {
    if (!await confirmDestructive(context, title: trf('تلغي متابعة {0}؟', [(f.name)]), action: tr('إلغاء المتابعة'))) return;
    if (!mounted) return;
    try {
      await repoOf(context).unfollow(f.id);
      _reload();
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final code = app.profile?.friendCode;
    return InlinePage(
      title: tr('ربعي'),
      previousTitle: _back,
      trailing: app.signedIn
          ? GlassIconButton(
              symbol: 'person.badge.plus',
              fallback: AppIcons.person_add,
              label: tr('ضيف صديق'),
              onPressed: _add,
            )
          : null,
      onRefresh: app.signedIn
          ? () async {
              final f = repoOf(context).following();
              setState(() => _future = f);
              await f;
            }
          : null,
      children: [
        if (!app.signedIn)
          const _NeedsAccount()
        else ...[
          if (code != null)
            _section(
              header: Text(tr('كود صداقتك'), style: Txt.title3),
              footer: Text(tr('دزّه لربعك حتى يضيفوك ويشوفون تقييماتك.')),
              children: [
                _Row(
                  label: trf('انسخ كودك {0}', [code]),
                  onTap: () => _copyCode(context, code),
                  title: Text(
                    code,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 4),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(tr('انسخ'),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.accentInk)),
                      const SizedBox(width: 6),
                      Icon(AppIcons.doc_on_doc, size: 18, color: AppColors.accentInk),
                    ],
                  ),
                ),
              ],
            ),
          FutureBuilder<List<Friend>>(
            key: ValueKey(_viewer),
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const _Loading();
              if (snap.hasError) return ErrorRetry(message: friendlyError(snap.error!), onRetry: _reload);
              final list = snap.data ?? const <Friend>[];
              return _section(
                header: Text(list.isEmpty ? tr('تتابعهم') : trf('تتابعهم ({0})', [(formatCount(list.length))]), style: Txt.title3),
                children: [
                  if (list.isEmpty) EmptyNote(tr('ما تتابع أحد بعد.'), icon: AppIcons.person_2),
                  for (final f in list)
                    _Row(
                      leading: Avatar(name: f.name, size: 40),
                      title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(trf('{0} نقطة · {1}', [(formatCount(f.points)), (levelFor(f.points).title)])),
                      trailing: _RowAction(text: tr('إلغاء المتابعة'), onTap: () => _unfollow(f)),
                    ),
                  _Row(
                    leading: Icon(AppIcons.person_add, size: 22, color: AppColors.accentInk),
                    title: Text(tr('ضيف صديق بكوده'),
                        style: TextStyle(color: AppColors.accentInk, fontWeight: FontWeight.w600)),
                    onTap: _add,
                  ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────── settings

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
    if (!await confirmDestructive(context, title: tr('تطلع من حسابك؟'), action: tr('تسجيل خروج'))) return;
    if (!context.mounted) return;
    final repo = repoOf(context);
    final router = GoRouter.of(context);
    try {
      await repo.signOut();
      router.go('/account');
      if (context.mounted) toast(context, tr('طلعت من حسابك'));
    } catch (e) {
      if (context.mounted) toastError(context, e);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmDestructive(
      context,
      title: tr('تحذف حسابك نهائياً؟'),
      message: tr('راح تنمسح نقاطك وتقييماتك وحجوزاتك وطلعاتك، وما تگدر ترجعها.'),
      action: tr('احذف حسابي'),
    );
    if (!ok || !context.mounted) return;
    final repo = repoOf(context);
    final router = GoRouter.of(context);
    try {
      await repo.deleteAccount();
      router.go('/account');
      if (context.mounted) toast(context, tr('انحذف حسابك'));
    } catch (e) {
      if (context.mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.profile;
    return InlinePage(
      title: tr('الإعدادات'),
      previousTitle: _back,
      children: [
        if (app.signedIn) const SafetyListButton(),
        if (app.signedIn)
          _section(
            header: Text(tr('التنبيهات'), style: Txt.title3),
            footer: Text(tr('تأكيد الحجوزات، وتذكير قبل الطلعة وبعدها.')),
            children: [
              CupertinoListTile(
                leading: const TileIcon(AppIcons.bell_fill, Color(0xFFFF3B30)),
                title: Text(tr('الإشعارات')),
                trailing: AppSwitch(
                  value: profile?.notifications ?? false,
                  label: tr('الإشعارات'),
                  onChanged: profile == null
                      ? null
                      : (v) async {
                          try {
                            await repoOf(context).updateProfile(notifications: v);
                            await app.refreshProfile();
                          } catch (e) {
                            if (context.mounted) toastError(context, e);
                          }
                        },
                ),
              ),
            ],
          ),
        _section(
          header: Text(tr('اللغة'), style: Txt.title3),
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: AppSegmented(
                  labels: const ['العربية', 'English'],
                  index: language.value.index,
                  label: tr('اللغة'),
                  onChanged: (i) {
                    HapticFeedback.selectionClick();
                    language.value = AppLanguage.values[i];
                  },
                ),
              ),
            ),
          ],
        ),
        _section(
          header: Text(tr('المظهر'), style: Txt.title3),
          footer: Text(tr('«تلقائي» يمشي ويا وضع تلفونك.')),
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: ValueListenableBuilder<Appearance>(
                  valueListenable: appearance,
                  builder: (_, current, __) => AppSegmented(
                    labels: [for (final a in Appearance.values) a.label],
                    index: current.index,
                    label: tr('المظهر'),
                    onChanged: (i) {
                      HapticFeedback.selectionClick();
                      appearance.value = Appearance.values[i];
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        if (app.signedIn)
          _section(
            header: Text(tr('الحساب'), style: Txt.title3),
            footer: Text(tr('حذف الحساب يمسح كل بياناتك نهائياً.')),
            children: [
              CupertinoListTile(
                title: Text(tr('تسجيل خروج'), style: TextStyle(color: AppColors.danger)),
                onTap: () => _signOut(context),
              ),
              CupertinoListTile(
                title: Text(tr('حذف الحساب'), style: TextStyle(color: AppColors.danger)),
                onTap: () => _delete(context),
              ),
            ],
          ),
        const SafetyLinks(),
      ],
    );
  }
}
