import 'dart:ui' show ImageFilter;
import 'package:yalla_netla3/widgets/glass_surface.dart';
import 'package:yalla_netla3/widgets/moderation.dart';
import 'package:yalla_netla3/widgets/app_motion.dart';
import '../venue/editor.dart';
import 'package:flutter/cupertino.dart';
import '../../widgets/outly.dart';
import 'package:flutter/material.dart';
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

/// Venue dashboard for restaurant/cafe staff (rows in `place_members`):
/// the month in numbers, guests' codes, replies, bookings, offers, events, menu.
class OwnerScreen extends StatefulWidget {
  const OwnerScreen({super.key, this.venueId});

  /// Outly's own admin opens any venue here with an owner's tools.
  final String? venueId;

  @override
  State<OwnerScreen> createState() => _OwnerScreenState();
}

class _OwnerScreenState extends State<OwnerScreen> with RefreshReviews<OwnerScreen> {
 @override void reloadReviews(){_load();}
  String? _placeId;
  String? _viewer;
  String? _role;
  final _updating = <String>{};
  int _tab = 0;
  Future<PlaceStats>? _stats;
  Future<List<Review>>? _reviews;
  Future<List<(Booking, String)>>? _bookings;
  Future<List<MenuItem>>? _menu;

  void _load() {
    final id = _placeId;
    if (id == null || !mounted) return;
    final owner = _role == 'owner';
    final repo = repoOf(context);
    setState(() {
      _stats = owner ? repo.placeStats(id) : null;
      _reviews = owner ? repo.reviewsFor(id, limit: 30) : null;
      _bookings = repo.venueBookings(id);
      _menu = owner ? repo.menu(id) : null;
      // Preloaded tabs may not mount before the response arrives. A later
      // FutureBuilder still receives the original result or error.
      _stats?.ignore();
      _reviews?.ignore();
      _bookings?.ignore();
      _menu?.ignore();
    });
  }

  List<Membership> _venues(AppState app) {
    final id = widget.venueId;
    if (id == null || app.profile?.isAdmin != true) return app.memberships;
    return [Membership(placeId: id, placeName: app.placeById(id)?.name ?? id, role: 'owner')];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app=context.watch<AppState>();
    final memberships = _venues(app);
    final current = memberships.where((m) => m.placeId == _placeId).firstOrNull ?? memberships.firstOrNull;
    if (_viewer != app.viewerId || _placeId != current?.placeId || _role != current?.role) {
      _viewer = app.viewerId;
      _select(current, defer:true);
    }
  }

  void _select(Membership? venue, {bool defer=false}) {
    _placeId=venue?.placeId;
    _role=venue?.role;
    _tab=_role=='staff'?1:0;
    _stats=null;
    _bookings=null;
    _reviews=null;
    _menu=null;
    if (venue==null) return;
    if (defer) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if(mounted && _placeId==venue.placeId) _load();
      });
    } else {
      _load();
    }
  }

  Future<void> _setStatus(Booking b, BookingStatus status) async {
    if(!_updating.add(b.id)) return;
    final viewer = _viewer;
    final venue = _placeId;
    try {
      final app = context.read<AppState>();
      await repoOf(context).setBookingStatus(b.id, status);
      if (b.userId == viewer) app.bookingsChanged();
      if(mounted && viewer==_viewer && venue==_placeId) HapticFeedback.mediumImpact();
    } catch (e) {
      if(mounted && viewer==_viewer && venue==_placeId) toastError(context,e);
    } finally {
      _updating.remove(b.id);
      if(mounted && viewer==_viewer && venue==_placeId) _load();
    }
  }

  Future<void> _arrived(Booking b) async {
    if (!_updating.add(b.id)) return;
    final viewer = _viewer;
    final venue = _placeId;
    bool here() => mounted && viewer == _viewer && venue == _placeId;
    try {
      final points = await repoOf(context).bookingAttended(b.id);
      if (here()) {
        HapticFeedback.mediumImpact();
        toast(
            context,
            points > 0
                ? (isEn ? 'Arrived. The guest got $points points' : 'وصل الزبون، وأخذ $points نقطة')
                : (isEn ? 'Marked as arrived' : 'تأشّر إنه وصل'));
      }
    } catch (e) {
      if (here()) toastError(context, e);
    } finally {
      _updating.remove(b.id);
      if (here()) _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final memberships = _venues(app);
    final staff = _role=='staff';
    final id = _placeId;
    final place = id == null ? null : app.placeById(id);

    final tabs =
        isEn ? ['Insights', 'Bookings', 'Offers', 'Menu'] : ['الأرقام', 'الحجوزات', 'العروض', 'المنيو'];
    return Scaffold(
        body: SafeArea(
            child: RefreshIndicator.adaptive(
                onRefresh: () async {
                  await Future.wait([app.refreshMemberships(),app.refreshPlaces()]);
                  if(mounted) _load();
                },
                child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
                  SliverToBoxAdapter(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: OutlyHeader(
                            logoLeft: true,
                            trailing: BackButton(onPressed: () {
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/account');
                              }
                            }))),
                    Padding(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                        child: Row(children: [
                          Expanded(
                              child: Text(staff ? (isEn?'Staff desk':'لوحة الموظف') : isEn ? 'Venue dashboard' : 'لوحة مالك المكان',
                                  style: Txt.title2.copyWith(fontSize: 25))),
                          if (place != null)
                            IconButton(
                                tooltip: isEn ? 'Preview venue' : 'عرض المكان',
                                icon: Icon(AppIcons.eye, color: AppColors.accentInk),
                                onPressed: () => context.push('/place/${place.id}'))
                        ])),
                    if (memberships.isEmpty)
                      EmptyNote(tr('حسابك مو مربوط بأي مكان.'), icon: AppIcons.building_2_fill)
                    else ...[
                      if (memberships.length > 1)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: ChipsRow(children: [
                              for (final m in memberships)
                                PillChip(
                                    label: m.placeName,
                                    active: m.placeId == id,
                                    onTap: () {
                                      _select(m);
                                    })
                            ])),
                      if (place != null)
                        _OwnerHero(
                            key: ValueKey((_viewer,place.id,_role)),
                            staff: staff,
                            place: place,
                            stats: _stats,
                            bookings: _bookings,
                            onScan: () async {
                              final code = await context.push<String>('/scan');
                              if (!context.mounted || code == null) return;
                              await context.push('/redeem/$code', extra: place.id);
                              if (mounted) _load();
                            },
                            onOffer: () => editOffer(context, place),
                            onBookings: staff ? _load : () => setState(() => _tab = 1),
                            onEdit: () => editVenue(context,place))
                      else if (app.placesLoading)
                        const CupertinoActivityIndicator()
                      else
                        ErrorRetry(
                            message: isEn ? 'Venue unavailable' : 'ما گدرنا نعرض المكان',
                            onRetry: app.loadPlaces)
                    ]
                  ])),
                  if (place != null) ...[
                    if (!staff) PinnedHeaderSliver(
                        child: ClipRect(
                            child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                            child: Container(
                                margin: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                                padding: const EdgeInsets.all(4),
                                decoration: panel(radius: 30),
                                child: Row(children: [
                                  for (final (i, label) in tabs.indexed)
                                    Expanded(
                                        child: Semantics(
                                            selected: _tab == i,
                                            button: true,
                                            child: InkWell(
                                                onTap: () => setState(() => _tab = i),
                                                child: AnimatedContainer(
                                                    duration: const Duration(milliseconds: 175),
                                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                                    height: 39,
                                                    alignment: Alignment.center,
                                                    decoration: BoxDecoration(
                                                        color:
                                                            _tab == i ? AppColors.accent : Colors.transparent,
                                                        borderRadius: BorderRadius.circular(25)),
                                                    child: FittedBox(
                                                        child: Text(label,
                                                            style: TextStyle(
                                                                fontSize: 14,
                                                                fontWeight: FontWeight.w700,
                                                                color: _tab == i
                                                                    ? Colors.white
                                                                    : AppColors.label)))))))
                                ]))))),
                    SliverToBoxAdapter(
                        child: SectionReveal(
                            key: ValueKey((_viewer,place.id,_role, _tab)),
                            child: switch (_tab) {
                              0 => _NumbersTab(stats: _stats, reviews: _reviews, onReplied: _load),
                              1 => _BookingsTab(
                                  bookings: _bookings, onStatus: _setStatus, onArrived: _arrived, onRetry: _load),
                              2 => _OffersTab(place: place),
                              _ => _MenuTab(place: place, menu: _menu, onChanged: _load),
                            })),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 32))
                ]))));
  }

}

class _OwnerHero extends StatelessWidget {
  final bool staff;
  const _OwnerHero({
    required this.staff,
    super.key,
    required this.place,
    required this.stats,
    required this.bookings,
    required this.onScan,
    required this.onOffer,
    required this.onBookings,
    required this.onEdit,
  });

  final Place place;
  final Future<PlaceStats>? stats;
  final Future<List<(Booking, String)>>? bookings;
  final VoidCallback onScan;
  final VoidCallback onOffer;
  final VoidCallback onBookings;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final status = openStatus(place.hours, DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            clipBehavior: Clip.antiAlias,
            decoration: panel(color: AppColors.accent, radius: 22),
            child: Stack(children: [
              if (place.photos.isNotEmpty)
                Positioned.fill(child: PlaceImage(url: place.photos.first, fallback: AppColors.accent))
              else
                const Positioned.fill(child: BrandPattern(color: Colors.white)),
              const Positioned.fill(
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x38001245), Color(0xF100103A)])))),
              Padding(
                  padding: const EdgeInsets.all(17),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      if (place.hours.isNotEmpty)
                        Flexible(
                            child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                    color: status.isOpen ? const Color(0xffe5ff56) : Colors.white,
                                    borderRadius: BorderRadius.circular(15)),
                                child: Text(status.label,
                                    style: const TextStyle(
                                        color: Colors.black, fontWeight: FontWeight.bold, fontSize: 12)))),
                      const Spacer(),
                      const Icon(Icons.star_rounded, color: Color(0xffffc238), size: 19),
                      Text(
                          place.reviewCount == 0
                              ? tr('جديد')
                              : '${place.rating.toStringAsFixed(1)} (${formatCount(place.reviewCount)})',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))
                    ]),
                    const SizedBox(height: 34),
                    Text(place.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Txt.title1.copyWith(color: Colors.white)),
                    Text([place.typeLabel, place.area].where((v) => v.isNotEmpty).join('  ·  '),
                        style: Txt.footnote.copyWith(color: Colors.white)),
                    if (!staff) ...[const Divider(height: 24, color: Colors.white30),
                    Text(isEn ? 'Last 30 days' : 'آخر ٣٠ يوم',
                        style: Txt.footnote.copyWith(color: Colors.white70)),
                    const SizedBox(height: 6),
                    FutureBuilder<PlaceStats>(
                        future: stats,
                        builder: (context, snap) {
                          final s = snap.data;
                          return Row(children: [
                            for (final (v, label) in [
                              (s?.broughtGuests, isEn ? 'Guests' : 'زبائن'),
                              (s?.bookings, isEn ? 'Bookings' : 'حجوزات'),
                              (s?.redemptions, isEn ? 'Redeemed' : 'عروض مستخدمة')
                            ])
                              Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(v == null ? (snap.hasError ? '–' : '…') : formatCount(v),
                                    style: Txt.title2.copyWith(color: const Color(0xffe5ff56))),
                                FittedBox(
                                    child: Text(label, style: Txt.footnote.copyWith(color: Colors.white)))
                              ]))
                          ]);
                        })
                  ]]))
            ])),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
          child: FutureBuilder<List<(Booking, String)>>(
            future: bookings,
            builder: (context, snap) {
              final pending =
                  (snap.data ?? const []).where((e) => e.$1.status == BookingStatus.pending).length;
              if (staff) {
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 56)),
                      onPressed: onScan,
                      icon: const Icon(AppIcons.qrcode_viewfinder, size: 24),
                      label: Text(isEn ? 'Scan offer code' : 'امسح كود العرض')),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(child: Text(isEn ? 'Bookings' : 'الحجوزات', style: Txt.title2)),
                    if (pending > 0)
                      Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                              color: AppColors.amberTint, borderRadius: BorderRadius.circular(20)),
                          child: Text(isEn ? '$pending to answer' : '$pending ينتظر ردك',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.amberInk))),
                  ]),
                  const SizedBox(height: 10),
                ]);
              }
              return Row(
                children: [
                  Expanded(
                      child: _QuickAction(
                          icon: AppIcons.qrcode_viewfinder,
                          label: isEn ? 'Scan code' : 'امسح الكود',
                          onTap: onScan,
                          primary: true)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _QuickAction(
                          icon: staff ? Icons.refresh : AppIcons.calendar_badge_plus,
                          label: staff ? (isEn ? 'Refresh' : 'تحديث') : tr('الحجوزات'),
                          onTap: onBookings,
                          badge: pending)),
                  if(!staff) ...[const SizedBox(width: 8),
                  Expanded(
                      child: _QuickAction(icon: AppIcons.tag_fill, label: tr('عرض جديد'), onTap: onOffer)),
                  const SizedBox(width: 8),
                  Expanded(child: _QuickAction(icon: AppIcons.pencil, label: tr('تعديل'), onTap: onEdit)),],
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction(
      {required this.icon, required this.label, required this.onTap, this.primary = false, this.badge = 0});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Colors.white : AppColors.accentInk;
    return Tappable(
      label: badge > 0 ? trf('{0}، {1} بانتظار التأكيد', [label, badge]) : label,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        height: 78,
        decoration: glassBox(color: primary ? AppColors.accent : null),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 24, color: fg),
                  const SizedBox(height: 6),
                  Text(label,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: primary ? Colors.white : AppColors.label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if (badge > 0)
              PositionedDirectional(
                top: 8,
                end: 8,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(10)),
                  child: Text('$badge',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────── numbers

String _delta(int now, int before) {
  if (before == 0) return now == 0 ? '' : tr('جديد');
  final pct = ((now - before) * 100 / before).round();
  return pct >= 0 ? '\u2066+$pct%\u2069' : '\u2066$pct%\u2069';
}

class _NumbersTab extends StatelessWidget {
  const _NumbersTab({required this.stats, required this.reviews, required this.onReplied});
  final Future<PlaceStats>? stats;
  final Future<List<Review>>? reviews;
  final VoidCallback onReplied;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FutureBuilder<PlaceStats>(
          future: stats,
          builder: (context, snap) {
            if (snap.hasError) return ErrorRetry(message: friendlyError(snap.error!), onRetry: onReplied);
            final s = snap.data;
            if (s == null)
              return const Padding(padding: EdgeInsets.all(30), child: CupertinoActivityIndicator());
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                  child: GridView.count(
                    padding: EdgeInsets.zero,
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: 54 + MediaQuery.textScalerOf(context).scale(68),
                    children: [
                      _Stat(
                          value: s.views,
                          label: tr('شافوا مكانك'),
                          icon: AppIcons.eye_fill,
                          tint: const Color(0xFF5856D6),
                          delta: _delta(s.views, s.viewsPrev)),
                      _Stat(
                          value: s.calls,
                          label: tr('اتصلوا'),
                          icon: AppIcons.phone_fill,
                          tint: const Color(0xFF34C759),
                          delta: _delta(s.calls, s.callsPrev)),
                      _Stat(
                          value: s.whatsapp,
                          label: tr('راسلوك واتساب'),
                          icon: AppIcons.chat_bubble_fill,
                          tint: const Color(0xFF30B0C7),
                          delta: _delta(s.whatsapp, s.whatsappPrev)),
                      _Stat(
                          value: s.directions,
                          label: tr('طلبوا الطريق'),
                          icon: AppIcons.location_fill,
                          tint: const Color(0xFF007AFF)),
                      _Stat(
                          value: s.bookings,
                          label: tr('حجوزات'),
                          icon: AppIcons.calendar,
                          tint: const Color(0xFFFF9500)),
                      _Stat(
                          value: s.reviews,
                          label: tr('تقييمات جديدة'),
                          icon: AppIcons.star_fill,
                          tint: AppColors.rose),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _WeekChart(byWeekday: s.byWeekday),
              ],
            );
          },
        ),
        const SizedBox(height: 22),
        SectionHeader(tr('تقييمات تستنى ردك')),
        const SizedBox(height: 8),
        FutureBuilder<List<Review>>(
          future: reviews,
          builder: (context, snap) {
            final list = (snap.data ?? const <Review>[]).where((r) => r.reply == null).take(5).toList();
            if (!snap.hasData && snap.connectionState == ConnectionState.waiting) {
              return const Padding(padding: EdgeInsets.all(20), child: CupertinoActivityIndicator());
            }
            if (list.isEmpty) return EmptyNote(tr('رديت على كل التقييمات.'), icon: AppIcons.checkmark_seal);
            return Column(children: [for (final r in list) _ReplyCard(review: r, onReplied: onReplied)]);
          },
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(
      {required this.value, required this.label, required this.icon, required this.tint, this.delta = ''});
  final int value;
  final String label;
  final IconData icon;
  final Color tint;
  final String delta;

  @override
  Widget build(BuildContext context) {
    final up = !delta.contains('-');
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: panel(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: tint),
          const SizedBox(height: 4),
          Text(formatCount(value), style: Txt.title3),
          Text(label, style: Txt.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (delta.isNotEmpty)
            Text(delta,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: up ? AppColors.accentInk : AppColors.danger)),
        ],
      ),
    );
  }
}

class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.byWeekday});
  final Map<int, int> byWeekday;

  // Saturday first, the Iraqi week.
  static const _order = [6, 7, 1, 2, 3, 4, 5];
  static Map<int, String> get _names => {
        6: tr('سبت'),
        7: tr('أحد'),
        1: tr('اثنين'),
        2: tr('ثلاثاء'),
        3: tr('أربعاء'),
        4: tr('خميس'),
        5: tr('جمعة')
      };

  @override
  Widget build(BuildContext context) {
    final maxV = byWeekday.values.fold<int>(0, (a, b) => a > b ? a : b);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Gap.pad),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: panel(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('الحجوزات حسب اليوم'), style: Txt.headline),
          const SizedBox(height: 10),
          if (maxV == 0)
            Text(tr('ماكو حجوزات بآخر 30 يوم بعد.'), style: Txt.footnote)
          else
            SizedBox(
              height: 70 + MediaQuery.textScalerOf(context).scale(40),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final d in _order)
                    Expanded(
                      child: Semantics(
                        label: trf('{0}: {1} حجز', [(_names[d]), (byWeekday[d] ?? 0)]),
                        excludeSemantics: true,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text('${byWeekday[d] ?? 0}', style: Txt.caption),
                            const SizedBox(height: 2),
                            Container(
                              height: 4 + 56 * (byWeekday[d] ?? 0) / maxV,
                              margin: const EdgeInsets.symmetric(horizontal: 5),
                              decoration: BoxDecoration(
                                color:
                                    (byWeekday[d] ?? 0) == maxV ? AppColors.accentInk : AppColors.fillStrong,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(child: Text(_names[d]!, style: const TextStyle(fontSize: 10))),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ReplyCard extends StatelessWidget {
  const _ReplyCard({required this.review, required this.onReplied});
  final Review review;
  final VoidCallback onReplied;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(Gap.pad, 0, Gap.pad, 10),
      padding: const EdgeInsets.all(14),
      decoration: panel(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(review.authorName, style: Txt.headline)),SafetyMenu(review),
              Stars(value: review.rating.toDouble(), size: 13),
            ],
          ),
          Text(relativeDay(review.createdAt, DateTime.now()), style: Txt.footnote),
          const SizedBox(height: 6),
          Text(review.body, style: Txt.subhead),
          const SizedBox(height: 10),
          Tappable(
            label: trf('رد على {0}', [(review.authorName)]),
            onTap: () async {
              if (await replyTo(context, review)) onReplied();
            },
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.label, borderRadius: BorderRadius.circular(18)),
              child: Text(trf('رد على {0}', [(review.authorName)]),
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.onLabel)),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReplyForm extends StatefulWidget {
  const _ReplyForm({required this.review});
  final Review review;

  @override
  State<_ReplyForm> createState() => _ReplyFormState();
}

class _ReplyFormState extends State<_ReplyForm> {
  late final _body = TextEditingController(text: widget.review.reply?.body ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('«${widget.review.body}»', style: Txt.secondary, maxLines: 4, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 12),
        TextField(
          controller: _body,
          autofocus: true,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: tr('شكراً لزيارتك… ردك يشوفه الكل')),
        ),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
          onPressed: _busy || _body.text.trim().length < 2
              ? null
              : () async {
                  setState(() => _busy = true);
                  try {
                    await repoOf(context).replyToReview(widget.review.id, _body.text);
                    if (context.mounted) Navigator.of(context).pop(true);
                  } catch (e) {
                    if (context.mounted) {
                      setState(() => _busy = false);
                      toastError(context, e);
                    }
                  }
                },
          child: Text(tr('انشر الرد')),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────── bookings

class _BookingsTab extends StatelessWidget {
  const _BookingsTab(
      {required this.bookings, required this.onStatus, required this.onArrived, required this.onRetry});
  final Future<List<(Booking, String)>>? bookings;
  final void Function(Booking, BookingStatus) onStatus;
  final ValueChanged<Booking> onArrived;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<(Booking, String)>>(
      future: bookings,
      builder: (context, snap) {
        if (!snap.hasData && snap.connectionState == ConnectionState.waiting) {
          return const Padding(
              padding: EdgeInsets.all(40), child: Center(child: CupertinoActivityIndicator()));
        }
        if (snap.hasError) return ErrorRetry(message: friendlyError(snap.error!), onRetry: onRetry);
        final all = snap.data ?? const <(Booking, String)>[];
        final list = [
          ...all.where((e) => e.$1.status == BookingStatus.pending),
          ...all.where((e) => e.$1.status != BookingStatus.pending && !e.$1.attended),
          ...all.where((e) => e.$1.attended),
        ];
        if (list.isEmpty) return EmptyNote(tr('ماكو حجوزات جاية.'), icon: AppIcons.calendar);
        return Column(
          children: [
            for (final (b, guest) in list)
              _BookingCard(
                  booking: b, guest: guest, onStatus: (s) => onStatus(b, s), onArrived: () => onArrived(b)),
          ],
        );
      },
    );
  }
}

String _dayLabel(DateTime d) {
  final days = d.difference(dateOnly(baghdadNow())).inDays;
  if (days == 0) return isEn ? 'Today' : 'اليوم';
  if (days == 1) return isEn ? 'Tomorrow' : 'باچر';
  if (days == -1) return isEn ? 'Yesterday' : 'البارحة';
  return formatDate(d);
}

String _guests(int n) => isEn
    ? (n == 1 ? '1 person' : '$n people')
    : switch (n) { 1 => 'شخص واحد', 2 => 'شخصين', <= 10 => '$n أشخاص', _ => '$n شخص' };

class _BookingCard extends StatelessWidget {
  const _BookingCard(
      {required this.booking, required this.guest, required this.onStatus, required this.onArrived});

  final Booking booking;
  final String guest;
  final ValueChanged<BookingStatus> onStatus;
  final VoidCallback onArrived;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final note = b.note;
    return Container(
      margin: const EdgeInsets.fromLTRB(Gap.pad, 0, Gap.pad, 10),
      padding: const EdgeInsets.all(14),
      decoration: panel(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Avatar(name: guest, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(guest, style: Txt.headline),
                    Text('${_dayLabel(b.date)} ${formatTime12(b.time)} · ${_guests(b.people)}',
                        style: Txt.subhead),
                  ],
                ),
              ),
              if (b.attended)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(AppIcons.checkmark_circle_fill, size: 18, color: AppColors.accentInk),
                  const SizedBox(width: 4),
                  Text(isEn ? 'Arrived' : 'وصل',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.accentInk)),
                ])
              else
                StatusPill(status: b.status),
            ],
          ),
          if (note != null && note.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: glassBox(radius: 14, color: AppColors.glassTile, lifted: false),
              child: Text(trf('ملاحظة: {0}', [note]), style: Txt.subhead),
            ),
          ],
          // From the day of the booking: the guest showed up, and gets the points.
          if (b.status == BookingStatus.confirmed &&
              !b.attended &&
              !b.date.isAfter(dateOnly(baghdadNow()))) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 44)),
                onPressed: () => _ask(
                    context,
                    isEn ? 'Did $guest arrive?' : '$guest وصل؟',
                    isEn
                        ? 'The guest gets 20 points. This cannot be undone.'
                        : 'ياخذ 20 نقطة، وما يصير ترجعها بعدين.',
                    isEn ? 'Yes, arrived' : 'إي، وصل',
                    onArrived),
                icon: const Icon(AppIcons.check_circle, size: 20),
                label: Text(isEn ? 'Guest arrived' : 'الزبون وصل')),
          ],
          if (b.status == BookingStatus.pending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accent,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 44)),
                    onPressed: () => onStatus(BookingStatus.confirmed),
                    child: Text(tr('أكّد')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      foregroundColor: AppColors.danger,
                      side: BorderSide(color: AppColors.danger),
                    ),
                    onPressed: () => _ask(
                        context,
                        isEn ? 'Decline this booking?' : 'تعتذر من حجز $guest؟',
                        isEn ? 'The guest will see it as cancelled.' : 'الحجز ينلغي ويطلع للزبون ملغي.',
                        isEn ? 'Decline' : 'إي، اعتذر',
                        () => onStatus(BookingStatus.cancelled)),
                    child: Text(tr('اعتذر')),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────── offers & events

class _OffersTab extends StatelessWidget {
  const _OffersTab({required this.place});
  final Place place;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final offers = app.offersFor(place.id);
    final events = app.eventsFor(place.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(tr('العروض'), action: tr('عرض جديد'), onAction: () => editOffer(context, place)),
        const SizedBox(height: 8),
        if (offers.isEmpty) EmptyNote(tr('ماكو عروض. العرض يجيب زباين، وكل كود ينمسح ينحسب بأرقامك.')),
        for (final o in offers)
          _ItemCard(
            title: o.title,
            subtitle: [
              if (o.details != null) o.details!,
              o.minPoints > 0 ? trf('من {0} نقطة', [(formatCount(o.minPoints))]) : tr('لكل الأعضاء'),
              if (o.endsAt != null) trf('لحد {0}', [(formatDate(o.endsAt!, withDay: false))]),
            ].join(' · '),
            action: tr('وقّف العرض'),
            onEdit: () => editOffer(context, place, o),
            onAction: () => stopOffer(context, o),
          ),
        const SizedBox(height: 18),
        SectionHeader(tr('الفعاليات'), action: tr('فعالية جديدة'), onAction: () => editEvent(context, place)),
        const SizedBox(height: 8),
        if (events.isEmpty) EmptyNote(tr('مباراة على الشاشة؟ ليلة موسيقى؟ ضيفها حتى تطلع بالرئيسية.')),
        for (final e in events)
          _ItemCard(
            title: e.title,
            subtitle: '${e.kind.label} · ${eventWhen(e.startsAt)}',
            action: tr('احذف'),
            onEdit: () => editEvent(context, place, e),
            onAction: () => removeEvent(context, e),
          ),
      ],
    );
  }
}

// The venue's forms, shared by this dashboard and the admin's edit mode.

Future<void> editOffer(BuildContext context, Place place, [Offer? offer]) async {
  final ok = await showAppSheet<bool>(context,
      title: offer == null ? tr('عرض جديد') : (isEn ? 'Edit offer' : 'عدّل العرض'),
      builder: (_) => _OfferForm(place: place, offer: offer));
  if (ok != true || !context.mounted) return;
  await context.read<AppState>().refreshPlaces();
  if (context.mounted) toast(context, offer == null ? tr('نزل العرض') : tr('انحفظت المعلومات'));
}

Future<void> stopOffer(BuildContext context, Offer offer) async {
  if (!await confirmDestructive(context,
      title: trf('توقّف «{0}»؟', [(offer.title)]), action: tr('وقّف العرض'))) return;
  if (!context.mounted) return;
  try {
    await repoOf(context).endOffer(offer.id);
    if (context.mounted) await context.read<AppState>().refreshPlaces();
  } catch (e) {
    if (context.mounted) toastError(context, e);
  }
}

Future<void> editEvent(BuildContext context, Place place, [CityEvent? event]) async {
  final ok = await showAppSheet<bool>(context,
      title: event == null ? tr('فعالية جديدة') : (isEn ? 'Edit event' : 'عدّل الفعالية'),
      builder: (_) => _EventForm(place: place, event: event));
  if (ok != true || !context.mounted) return;
  await context.read<AppState>().refreshPlaces();
  if (context.mounted) toast(context, event == null ? tr('انضافت الفعالية') : tr('انحفظت المعلومات'));
}

Future<void> removeEvent(BuildContext context, CityEvent event) async {
  if (!await confirmDestructive(context,
      title: trf('تحذف «{0}»؟', [(event.title)]), action: tr('احذف الفعالية'))) return;
  if (!context.mounted) return;
  try {
    await repoOf(context).deleteEvent(event.id);
    if (context.mounted) await context.read<AppState>().refreshPlaces();
  } catch (e) {
    if (context.mounted) toastError(context, e);
  }
}

/// True when something was saved.
Future<bool> editMenuItem(BuildContext context, Place place, List<MenuItem> menu, [MenuItem? item]) async =>
    await showAppSheet<bool>(context,
        title: item == null ? tr('أكلة جديدة') : (isEn ? 'Edit item' : 'عدّل الأكلة'),
        builder: (_) => _MenuItemForm(
            place: place, sections: menu.map((i) => i.section).toSet().toList(), item: item)) ==
    true;

Future<bool> removeMenuItem(BuildContext context, MenuItem item) async {
  if (!await confirmDestructive(context, title: trf('تحذف «{0}»؟', [(item.name)]), action: tr('احذف'))) {
    return false;
  }
  if (!context.mounted) return false;
  try {
    await repoOf(context).deleteMenuItem(item.id);
    return true;
  } catch (e) {
    if (context.mounted) toastError(context, e);
    return false;
  }
}

Future<bool> replyTo(BuildContext context, Review review) async {
  final ok =
      await showAppSheet<bool>(context, title: tr('ردك'), builder: (_) => _ReplyForm(review: review));
  if (ok == true && context.mounted) toast(context, tr('انشر ردك'));
  return ok == true;
}

class _ItemCard extends StatelessWidget {
  const _ItemCard(
      {required this.title,
      required this.subtitle,
      required this.action,
      required this.onEdit,
      required this.onAction});
  final VoidCallback onEdit;
  final String title;
  final String subtitle;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(Gap.pad, 0, Gap.pad, 10),
      padding: const EdgeInsets.all(14),
      decoration: panel(),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(title, style: Txt.headline), Text(subtitle, style: Txt.footnote)],
            ),
          ),
          IconButton(
              tooltip: isEn ? 'Edit $title' : 'عدّل $title',
              icon: Icon(AppIcons.pencil, size: 19, color: AppColors.accentInk),
              onPressed: onEdit),
          Tappable(
            label: action,
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(action,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.danger)),
            ),
          ),
        ],
      ),
    );
  }
}

class _OfferForm extends StatefulWidget {
  const _OfferForm({required this.place, this.offer});
  final Place place;
  final Offer? offer;

  @override
  State<_OfferForm> createState() => _OfferFormState();
}

class _OfferFormState extends State<_OfferForm> {
  late final _title = TextEditingController(text: widget.offer?.title);
  late final _details = TextEditingController(text: widget.offer?.details);
  late int _minPoints = widget.offer?.minPoints ?? 0;

  /// From now. Null keeps the end date of the offer being edited.
  late int? _days = widget.offer == null ? 30 : null;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(tr('العرض'), top: 0),
        TextField(
          controller: _title,
          maxLength: 80,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: tr('مثلاً: خصم 10% على الفاتورة')),
        ),
        FieldLabel(tr('التفاصيل (اختياري)'), top: 4),
        TextField(
            controller: _details,
            maxLength: 300,
            decoration: InputDecoration(hintText: tr('مثلاً: من الأحد للأربعاء'))),
        FieldLabel(tr('لمنو؟'), top: 4),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlidingSegmentedControl<int>(
            groupValue: _minPoints,
            children: {
              0: Padding(padding: EdgeInsets.symmetric(vertical: 7), child: Text(tr('للكل'))),
              250: Padding(padding: EdgeInsets.symmetric(vertical: 7), child: Text(tr('مستكشف'))),
              500: Padding(padding: EdgeInsets.symmetric(vertical: 7), child: Text(tr('خبير طلعات'))),
            },
            onValueChanged: (v) => setState(() => _minPoints = v ?? 0),
          ),
        ),
        const SizedBox(height: 8),
        FieldLabel(isEn ? 'How long?' : 'شكد يبقى؟', top: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (days, label) in [
            if (widget.offer != null) (null, isEn ? 'No change' : 'مثل ما هو'),
            (7, isEn ? 'A week' : 'أسبوع'),
            (30, isEn ? '30 days' : '30 يوم'),
            (90, isEn ? '90 days' : '90 يوم'),
          ])
            PillChip(label: label, active: _days == days, onTap: () => setState(() => _days = days)),
        ]),
        const SizedBox(height: 10),
        Text(
            isEn
                ? 'Each guest can use it once a day with a code the cashier scans.'
                : 'كل زبون ياخذه مرة باليوم بكود يمسحه الكاشير.',
            style: Txt.footnote),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
          onPressed: _busy || _title.text.trim().length < 3
              ? null
              : () async {
                  setState(() => _busy = true);
                  try {
                    final old = widget.offer;
                    old == null
                        ? await repoOf(context).addOffer(widget.place.id,
                            title: _title.text, details: _details.text, minPoints: _minPoints, days: _days ?? 30)
                        : await repoOf(context).updateOffer(old.id,
                            title: _title.text, details: _details.text, minPoints: _minPoints, days: _days);
                    if (context.mounted) Navigator.of(context).pop(true);
                  } catch (e) {
                    if (context.mounted) {
                      setState(() => _busy = false);
                      toastError(context, e);
                    }
                  }
                },
          child: Text(widget.offer == null ? tr('نزّل العرض') : tr('احفظ')),
        ),
      ],
    );
  }
}

const _eventTimes = ['17:00', '18:00', '19:00', '20:00', '21:00', '21:30', '22:00', '23:00'];

class _EventForm extends StatefulWidget {
  const _EventForm({required this.place, this.event});
  final Place place;
  final CityEvent? event;

  @override
  State<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<_EventForm> {
  late final _title = TextEditingController(text: widget.event?.title);
  late final _details = TextEditingController(text: widget.event?.details);
  late EventKind _kind = widget.event?.kind ?? EventKind.match;
  late DateTime _day = dateOnly(widget.event?.startsAt ?? DateTime.now());
  late String _time = switch (widget.event?.startsAt) {
    final t? => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}',
    _ => '21:00'
  };
  late final _times = {..._eventTimes, _time}.toList()..sort();
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final parts = _time.split(':');
    final startsAt = DateTime(_day.year, _day.month, _day.day, int.parse(parts[0]), int.parse(parts[1]));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(tr('نوعها'), top: 0),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in EventKind.values)
              PillChip(
                  label: k.label, icon: k.icon, active: _kind == k, onTap: () => setState(() => _kind = k)),
          ],
        ),
        FieldLabel(tr('العنوان')),
        TextField(
          controller: _title,
          maxLength: 100,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: tr('مثلاً: نهائي الدوري على شاشة كبيرة')),
        ),
        FieldLabel(tr('اليوم'), top: 4),
        DayStrip(selected: _day, days: 21, onChanged: (d) => setState(() => _day = d)),
        FieldLabel(tr('الساعة')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in _times)
              PillChip(label: formatTime12(t), active: _time == t, onTap: () => setState(() => _time = t)),
          ],
        ),
        FieldLabel(tr('تفاصيل (اختياري)')),
        TextField(
            controller: _details,
            maxLength: 300,
            decoration: InputDecoration(hintText: tr('مثلاً: احجز قبل بساعة'))),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
          onPressed: _busy || _title.text.trim().length < 3 ||
                  // One that already started can still have its words corrected.
                  (startsAt.isBefore(DateTime.now()) && startsAt != widget.event?.startsAt)
              ? null
              : () async {
                  setState(() => _busy = true);
                  try {
                    final old = widget.event;
                    old == null
                        ? await repoOf(context).addEvent(widget.place.id,
                            kind: _kind, title: _title.text, details: _details.text, startsAt: startsAt)
                        : await repoOf(context).updateEvent(old.id,
                            kind: _kind, title: _title.text, details: _details.text, startsAt: startsAt);
                    if (context.mounted) Navigator.of(context).pop(true);
                  } catch (e) {
                    if (context.mounted) {
                      setState(() => _busy = false);
                      toastError(context, e);
                    }
                  }
                },
          child: Text(widget.event == null ? tr('ضيف الفعالية') : tr('احفظ')),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────── menu

class _MenuTab extends StatelessWidget {
  const _MenuTab({required this.place, required this.menu, required this.onChanged});
  final Place place;
  final Future<List<MenuItem>>? menu;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MenuItem>>(
      future: menu,
      builder: (context, snap) {
        if (snap.hasError) return ErrorRetry(message: friendlyError(snap.error!), onRetry: onChanged);
        final items = snap.data ?? const <MenuItem>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(tr('المنيو'), action: tr('أكلة جديدة'), onAction: () async {
              if (await editMenuItem(context, place, items)) onChanged();
            }),
            const SizedBox(height: 8),
            if (!snap.hasData && snap.connectionState == ConnectionState.waiting)
              const Padding(padding: EdgeInsets.all(30), child: CupertinoActivityIndicator())
            else if (items.isEmpty)
              EmptyNote(tr('ضيف أكلاتك وأسعارها حتى الزبون يعرف شكد راح يدفع.'))
            else
              Container(
                margin: const EdgeInsets.symmetric(horizontal: Gap.pad),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: panel(),
                child: Column(
                  children: [
                    for (final i in items)
                      MenuRow(
                        item: i,
                        onEdit: () async {
                          if (await editMenuItem(context, place, items, i)) onChanged();
                        },
                        onDelete: () async {
                          if (await removeMenuItem(context, i)) onChanged();
                        },
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MenuItemForm extends StatefulWidget {
  const _MenuItemForm({required this.place, required this.sections, this.item});
  final MenuItem? item;
  final Place place;
  final List<String> sections;

  @override
  State<_MenuItemForm> createState() => _MenuItemFormState();
}

class _MenuItemFormState extends State<_MenuItemForm> {
  late final _section =
      TextEditingController(text: widget.item?.section ?? widget.sections.firstOrNull ?? tr('المنيو'));
  late final _name = TextEditingController(text: widget.item?.name);
  late final _price = TextEditingController(text: widget.item?.price?.toString());
  late final _desc = TextEditingController(text: widget.item?.description);
  late bool _popular = widget.item?.popular ?? false;
  bool _busy = false;

  @override
  void dispose() {
    _section.dispose();
    _name.dispose();
    _price.dispose();
    _desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final price = int.tryParse(_price.text.replaceAll(',', '').trim());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(tr('القسم'), top: 0),
        if (widget.sections.length > 1) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final sct in widget.sections)
                PillChip(
                    label: sct,
                    active: _section.text == sct,
                    onTap: () => setState(() => _section.text = sct)),
            ],
          ),
          const SizedBox(height: 8),
        ],
        TextField(controller: _section, maxLength: 40, onChanged: (_) => setState(() {})),
        FieldLabel(tr('اسم الأكلة'), top: 4),
        TextField(
            controller: _name,
            maxLength: 80,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: tr('مثلاً: كباب عراقي'))),
        FieldLabel(tr('السعر بالدينار'), top: 4),
        TextField(
          controller: _price,
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: '10000'),
        ),
        FieldLabel(tr('وصف (اختياري)')),
        TextField(
            controller: _desc,
            maxLength: 200,
            decoration: InputDecoration(hintText: tr('مثلاً: ويا خبز تنور وسلطة'))),
        Row(
          children: [
            Expanded(child: Text(tr('من الأكثر طلباً'), style: Txt.body)),
            CupertinoSwitch(
                value: _popular,
                activeTrackColor: AppColors.accentInk,
                onChanged: (v) => setState(() => _popular = v)),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
          onPressed: _busy || _name.text.trim().isEmpty
              ? null
              : () async {
                  setState(() => _busy = true);
                  try {
                    final old = widget.item;
                    old == null
                        ? await repoOf(context).addMenuItem(widget.place.id,
                            section: _section.text,
                            name: _name.text,
                            price: price,
                            description: _desc.text,
                            popular: _popular)
                        : await repoOf(context).updateMenuItem(old.id,
                            section: _section.text,
                            name: _name.text,
                            price: price,
                            description: _desc.text,
                            popular: _popular);
                    if (context.mounted) Navigator.of(context).pop(true);
                  } catch (e) {
                    if (context.mounted) {
                      setState(() => _busy = false);
                      toastError(context, e);
                    }
                  }
                },
          child: Text(widget.item != null ? tr('احفظ') : price == null ? tr('ضيف') : trf('ضيف · {0}', [(formatIqd(price))])),
        ),
      ],
    );
  }
}

Future<void> _ask(BuildContext context, String title, String body, String yes, VoidCallback go) async {
  final ok = await showCupertinoDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (c) => CupertinoAlertDialog(title: Text(title), content: Text(body), actions: [
            CupertinoDialogAction(onPressed: () => Navigator.pop(c, false), child: Text(isEn ? 'Back' : 'رجوع')),
            CupertinoDialogAction(
                isDefaultAction: true, onPressed: () => Navigator.pop(c, true), child: Text(yes)),
          ]));
  if (ok == true) go();
}
