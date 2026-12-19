import 'provision.dart';
import 'management.dart';
import 'package:yalla_netla3/widgets/moderation.dart';
import 'package:yalla_netla3/widgets/app_motion.dart';
import 'venue_photos.dart';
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
  const OwnerScreen({super.key});

  @override
  State<OwnerScreen> createState() => _OwnerScreenState();
}

class _OwnerScreenState extends State<OwnerScreen> with RefreshReviews<OwnerScreen> {
 @override void reloadReviews(){_load();}
  String? _placeId;
  Future<Map<String,dynamic>>? _summary;
  List<Membership> managed(AppState app)=> app.profile?.isAdmin==true ?
  [for(final p in app.places) Membership(placeId:p.id,placeName:p.name,role:'owner')] : app.memberships;
  void refreshSummary(){
    if(mounted && context.read<AppState>().profile?.isAdmin==true)setState(()=>_summary=repoOf(context).managementSummary());
  }
  int _tab = 0;
  Future<PlaceStats>? _stats;
  Future<List<Review>>? _reviews;
  Future<List<(Booking, String)>>? _bookings;
  Future<List<MenuItem>>? _menu;

  void _load() {
    final id = _placeId;
    if (id == null) return;
    final repo = repoOf(context);
    setState(() {
      _stats = repo.placeStats(id);
      _reviews = repo.reviewsFor(id, limit: 30);
      _bookings = repo.venueBookings(id);
      _menu = repo.menu(id);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app=context.watch<AppState>();
    if(app.profile?.isAdmin==true){_summary??=repoOf(context).managementSummary();}else{_summary=null;}
    final memberships=managed(app);
    if (memberships.isEmpty) {
      _placeId = null;
    } else if (!memberships.any((m) => m.placeId == _placeId)) {
      _placeId = memberships.first.placeId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  Future<void> _setStatus(Booking b, BookingStatus s) async {
    try {
      await repoOf(context).setBookingStatus(b.id, s);
      HapticFeedback.mediumImpact();refreshSummary();
      if (mounted) _load();
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final memberships = managed(app);
    final id = _placeId;
    final place = id == null ? null : app.placeById(id);

    final tabs =
        isEn ? ['Insights', 'Bookings', 'Offers', 'Menu'] : ['الأرقام', 'الحجوزات', 'العروض', 'المنيو'];
    return Scaffold(
        body: SafeArea(
            child: RefreshIndicator.adaptive(
                onRefresh: () async {
                  _load();
                  refreshSummary();await app.refreshPlaces();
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
                              child: Text(_summary!=null?(isEn?'Management dashboard':'لوحة الإدارة'):isEn ? 'Venue dashboard' : 'لوحة مالك المكان',
                                  style: Txt.title2.copyWith(fontSize: 25, fontWeight: FontWeight.w900))),
                          if (place != null)
                            IconButton(
                                tooltip: isEn ? 'Preview venue' : 'عرض المكان',
                                icon: Icon(Icons.visibility_outlined, color: AppColors.accentInk),
                                onPressed: () => context.push('/place/${place.id}'))
                        ])),
                    if (app.profile?.isAdmin == true)
                      DirectoryActions(selected: id, onAdded: (next) {
                        _placeId = next;
                        _tab = 0;
                        refreshSummary();
                        _load();
                      }),
                    if(_summary!=null)ManagementPanel(data:_summary!,retry:refreshSummary,venues:memberships,selected:id,select:(v){_placeId=v;_tab=0;_load();}),
                    if (memberships.isEmpty && _summary==null)
                      EmptyNote(tr('حسابك مو مربوط بأي مكان.'), icon: AppIcons.building_2_fill)
                    else ...[
                      if (_summary==null&&memberships.length > 1)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: ChipsRow(children: [
                              for (final m in memberships)
                                PillChip(
                                    label: m.placeName,
                                    active: m.placeId == id,
                                    onTap: () {
                                      _placeId = m.placeId;
                                      _load();
                                    })
                            ])),
                      if (place != null)
                        _OwnerHero(
                            key: ValueKey(place.id),
                            place: place,
                            stats: _stats,
                            bookings: _bookings,
                            onScan: () async {
                              final code = await context.push<String>('/scan');
                              if (!context.mounted || code == null) return;
                              await context.push('/redeem/$code', extra: place.id);
                              if (mounted) _load();
                            },
                            onOffer: () => _newOffer(place),
                            onBookings: () => setState(() => _tab = 1),
                            onEdit: () => _editVenue(place))
                      else if (app.placesLoading)
                        const CupertinoActivityIndicator()
                      else
                        ErrorRetry(
                            message: isEn ? 'Venue unavailable' : 'ما گدرنا نعرض المكان',
                            onRetry: app.loadPlaces)
                    ]
                  ])),
                  if (place != null) ...[
                    PinnedHeaderSliver(
                        child: ColoredBox(
                            color: AppColors.bg,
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
                                ])))),
                    SliverToBoxAdapter(
                        child: SectionReveal(
                            key: ValueKey((place.id, _tab)),
                            child: switch (_tab) {
                              0 => _NumbersTab(stats: _stats, reviews: _reviews, onReplied: _load),
                              1 => _BookingsTab(bookings: _bookings, onStatus: _setStatus, onRetry: _load),
                              2 => _OffersTab(place: place),
                              _ => _MenuTab(place: place, menu: _menu, onChanged: _load),
                            })),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 32))
                ]))));
  }

  Future<void> _newOffer(Place place) async {
    final ok =
        await showAppSheet<bool>(context, title: tr('عرض جديد'), builder: (_) => _OfferForm(place: place));
    if (ok == true && mounted) {
      await context.read<AppState>().refreshPlaces();
      if (mounted) toast(context, tr('نزل العرض'));
    }
  }

  Future<void> _editVenue(Place place) async {
    final saved = await showAppSheet<bool>(context,
        title: tr('معلومات المكان'), builder: (_) => _VenueForm(place: place));
    if (saved == true && mounted) {
      await context.read<AppState>().refreshPlaces();
      if (mounted) toast(context, tr('انحفظت المعلومات'));
    }
  }
}

class _OwnerHero extends StatelessWidget {
  const _OwnerHero({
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
                    const Divider(height: 24, color: Colors.white30),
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
                  ]))
            ])),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
          child: FutureBuilder<List<(Booking, String)>>(
            future: bookings,
            builder: (context, snap) {
              final pending =
                  (snap.data ?? const []).where((e) => e.$1.status == BookingStatus.pending).length;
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
                          icon: AppIcons.calendar_badge_plus,
                          label: tr('الحجوزات'),
                          onTap: onBookings,
                          badge: pending)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: _QuickAction(icon: AppIcons.tag_fill, label: tr('عرض جديد'), onTap: onOffer)),
                  const SizedBox(width: 8),
                  Expanded(child: _QuickAction(icon: AppIcons.pencil, label: tr('تعديل'), onTap: onEdit)),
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
        decoration: BoxDecoration(
          color: primary ? AppColors.accent : AppColors.surface,
          border: Border.all(color: primary ? AppColors.accent : AppColors.separator),
          borderRadius: BorderRadius.circular(18),
        ),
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
              final ok = await showAppSheet<bool>(context,
                  title: tr('ردك'), builder: (_) => _ReplyForm(review: review));
              if (ok == true) {
                onReplied();
                if (context.mounted) toast(context, tr('انشر ردك'));
              }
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
  const _BookingsTab({required this.bookings, required this.onStatus, required this.onRetry});
  final Future<List<(Booking, String)>>? bookings;
  final void Function(Booking, BookingStatus) onStatus;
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
        final list = snap.data ?? const [];
        if (list.isEmpty) return EmptyNote(tr('ماكو حجوزات جاية.'), icon: AppIcons.calendar);
        return Column(
          children: [
            for (final (b, guest) in list)
              _BookingCard(booking: b, guest: guest, onStatus: (s) => onStatus(b, s)),
          ],
        );
      },
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking, required this.guest, required this.onStatus});

  final Booking booking;
  final String guest;
  final ValueChanged<BookingStatus> onStatus;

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
                    Text(
                        trf('{0} · {1} · {2} أشخاص',
                            [(formatDate(b.date)), (formatTime12(b.time)), (b.people)]),
                        style: Txt.footnote),
                  ],
                ),
              ),
              StatusPill(status: b.status),
            ],
          ),
          if (note != null && note.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.grouped, borderRadius: BorderRadius.circular(10)),
              child: Text(trf('ملاحظة: {0}', [note]), style: Txt.subhead),
            ),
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
                    onPressed: () => onStatus(BookingStatus.cancelled),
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
        SectionHeader(tr('العروض'), action: tr('عرض جديد'), onAction: () => _newOffer(context)),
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
            onAction: () async {
              if (!await confirmDestructive(context,
                  title: trf('توقّف «{0}»؟', [(o.title)]), action: tr('وقّف العرض'))) return;
              if (!context.mounted) return;
              try {
                await repoOf(context).endOffer(o.id);
                if (context.mounted) await context.read<AppState>().refreshPlaces();
              } catch (e) {
                if (context.mounted) toastError(context, e);
              }
            },
          ),
        const SizedBox(height: 18),
        SectionHeader(tr('الفعاليات'), action: tr('فعالية جديدة'), onAction: () => _newEvent(context)),
        const SizedBox(height: 8),
        if (events.isEmpty) EmptyNote(tr('مباراة على الشاشة؟ ليلة موسيقى؟ ضيفها حتى تطلع بالرئيسية.')),
        for (final e in events)
          _ItemCard(
            title: e.title,
            subtitle: '${e.kind.label} · ${eventWhen(e.startsAt)}',
            action: tr('احذف'),
            onAction: () async {
              if (!await confirmDestructive(context,
                  title: trf('تحذف «{0}»؟', [(e.title)]), action: tr('احذف الفعالية'))) return;
              if (!context.mounted) return;
              try {
                await repoOf(context).deleteEvent(e.id);
                if (context.mounted) await context.read<AppState>().refreshPlaces();
              } catch (err) {
                if (context.mounted) toastError(context, err);
              }
            },
          ),
      ],
    );
  }

  Future<void> _newOffer(BuildContext context) async {
    final ok =
        await showAppSheet<bool>(context, title: tr('عرض جديد'), builder: (_) => _OfferForm(place: place));
    if (ok == true && context.mounted) {
      await context.read<AppState>().refreshPlaces();
      if (context.mounted) toast(context, tr('نزل العرض'));
    }
  }

  Future<void> _newEvent(BuildContext context) async {
    final ok = await showAppSheet<bool>(context,
        title: tr('فعالية جديدة'), builder: (_) => _EventForm(place: place));
    if (ok == true && context.mounted) {
      await context.read<AppState>().refreshPlaces();
      if (context.mounted) toast(context, tr('انضافت الفعالية'));
    }
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard(
      {required this.title, required this.subtitle, required this.action, required this.onAction});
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
  const _OfferForm({required this.place});
  final Place place;

  @override
  State<_OfferForm> createState() => _OfferFormState();
}

class _OfferFormState extends State<_OfferForm> {
  final _title = TextEditingController();
  final _details = TextEditingController();
  int _minPoints = 0;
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
        Text(tr('العرض يبقى 30 يوم. كل زبون ياخذه مرة باليوم بكود يمسحه الكاشير.'), style: Txt.footnote),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
          onPressed: _busy || _title.text.trim().length < 3
              ? null
              : () async {
                  setState(() => _busy = true);
                  try {
                    await repoOf(context).addOffer(widget.place.id,
                        title: _title.text, details: _details.text, minPoints: _minPoints);
                    if (context.mounted) Navigator.of(context).pop(true);
                  } catch (e) {
                    if (context.mounted) {
                      setState(() => _busy = false);
                      toastError(context, e);
                    }
                  }
                },
          child: Text(tr('نزّل العرض')),
        ),
      ],
    );
  }
}

const _eventTimes = ['17:00', '18:00', '19:00', '20:00', '21:00', '21:30', '22:00', '23:00'];

class _EventForm extends StatefulWidget {
  const _EventForm({required this.place});
  final Place place;

  @override
  State<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<_EventForm> {
  final _title = TextEditingController();
  final _details = TextEditingController();
  EventKind _kind = EventKind.match;
  DateTime _day = dateOnly(DateTime.now());
  String _time = '21:00';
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
            for (final t in _eventTimes)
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
          onPressed: _busy || _title.text.trim().length < 3 || startsAt.isBefore(DateTime.now())
              ? null
              : () async {
                  setState(() => _busy = true);
                  try {
                    await repoOf(context).addEvent(widget.place.id,
                        kind: _kind, title: _title.text, details: _details.text, startsAt: startsAt);
                    if (context.mounted) Navigator.of(context).pop(true);
                  } catch (e) {
                    if (context.mounted) {
                      setState(() => _busy = false);
                      toastError(context, e);
                    }
                  }
                },
          child: Text(tr('ضيف الفعالية')),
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
              final ok = await showAppSheet<bool>(
                context,
                title: tr('أكلة جديدة'),
                builder: (_) =>
                    _MenuItemForm(place: place, sections: items.map((i) => i.section).toSet().toList()),
              );
              if (ok == true) onChanged();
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
                        onDelete: () async {
                          if (!await confirmDestructive(context,
                              title: trf('تحذف «{0}»؟', [(i.name)]), action: tr('احذف'))) return;
                          if (!context.mounted) return;
                          try {
                            await repoOf(context).deleteMenuItem(i.id);
                            onChanged();
                          } catch (e) {
                            if (context.mounted) toastError(context, e);
                          }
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
  const _MenuItemForm({required this.place, required this.sections});
  final Place place;
  final List<String> sections;

  @override
  State<_MenuItemForm> createState() => _MenuItemFormState();
}

class _MenuItemFormState extends State<_MenuItemForm> {
  late final _section =
      TextEditingController(text: widget.sections.isEmpty ? tr('المنيو') : widget.sections.first);
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _desc = TextEditingController();
  bool _popular = false;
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
                    await repoOf(context).addMenuItem(widget.place.id,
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
          child: Text(price == null ? tr('ضيف') : trf('ضيف · {0}', [(formatIqd(price))])),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────── venue info

const _openTimes = [
  '06:00',
  '08:00',
  '09:00',
  '10:00',
  '11:00',
  '12:00',
  '13:00',
  '14:00',
  '16:00',
  '17:00',
  '18:00'
];
const _closeTimes = ['22:00', '23:00', '00:00', '01:00', '02:00', '03:00', '04:00'];

class _VenueForm extends StatefulWidget {
  const _VenueForm({required this.place});
  final Place place;

  @override
  State<_VenueForm> createState() => _VenueFormState();
}

class _VenueFormState extends State<_VenueForm> {
  late String _open = widget.place.hours[DateTime.now().weekday]?.$1 ?? '12:00';
  late String _close = widget.place.hours[DateTime.now().weekday]?.$2 ?? '00:00';
  late final Set<Amenity> _amenities = {...widget.place.amenities};
  late final _wifi = TextEditingController(text: widget.place.wifiMbps?.toString() ?? '');
  late final _price = TextEditingController(text: widget.place.pricePerPerson?.toString() ?? '');
  late final _phone = TextEditingController(text: widget.place.phone ?? '');
  late final _whatsapp = TextEditingController(text: widget.place.whatsapp ?? '');
  bool _busy = false;
  bool _hoursChanged = false;
  List<VenuePhoto>? _photos;

  @override
  void dispose() {
    _wifi.dispose();
    _price.dispose();
    _phone.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await repoOf(context).updateVenue(
        widget.place.id,
        photos: _photos,
        hours: _hoursChanged ? {for (var d = 1; d <= 7; d++) d: (_open, _close)} : null,
        amenities: _amenities,
        wifiMbps: int.tryParse(_wifi.text.trim()) ?? 0,
        pricePerPerson: int.tryParse(_price.text.replaceAll(',', '').trim()) ?? 0,
        phone: _phone.text,
        whatsapp: _whatsapp.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toastError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final opens = {..._openTimes, _open}.toList()..sort();
    final closes = [..._closeTimes, if (!_closeTimes.contains(_close)) _close];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VenuePhotos(
          photos: _photos ?? widget.place.photos.map(VenuePhoto.existing).toList(),
          busy: _busy,
          onChanged: (items) => setState(() => _photos = items),
        ),
        if (_photos != null)
          Padding(padding: const EdgeInsets.only(bottom: 16),
            child: FilledButton(onPressed: _busy ? null : _save, child: Text(_busy
              ? (isEn ? 'Saving…' : 'جاري الحفظ…') : (isEn ? 'Save changes' : 'احفظ التغييرات')))),
        FieldLabel(tr('يفتح الساعة'), top: 0),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in opens)
            PillChip(label: clockWords(t), active: _open == t, onTap: () => setState(() { _hoursChanged = true; _open = t; })),
        ]),
        FieldLabel(tr('يسد الساعة')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in closes)
            PillChip(label: clockWords(t), active: _close == t, onTap: () => setState(() { _hoursChanged = true; _close = t; })),
        ]),
        const SizedBox(height: 6),
        Text(tr('نفس الساعات لكل أيام الأسبوع.'), style: Txt.footnote),
        FieldLabel(tr('الخدمات')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in Amenity.values)
            PillChip(
              label: a.label,
              icon: a.icon,
              active: _amenities.contains(a),
              onTap: () => setState(() => _amenities.contains(a) ? _amenities.remove(a) : _amenities.add(a)),
            ),
        ]),
        if (_amenities.contains(Amenity.wifi)) ...[
          FieldLabel(tr('سرعة الواي فاي (ميگا)')),
          TextField(controller: _wifi, keyboardType: TextInputType.number, textDirection: TextDirection.ltr),
        ],
        FieldLabel(tr('معدل صرف الشخص بالدينار')),
        TextField(
            controller: _price,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: '12500')),
        FieldLabel(tr('رقم الهاتف')),
        TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: '07700000000')),
        FieldLabel(tr('واتساب (بدون +)')),
        TextField(
            controller: _whatsapp,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: '9647700000000')),
        const SizedBox(height: 20),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
            onPressed: _busy ? null : _save,
            child: Text(tr('احفظ'))),
      ],
    );
  }
}
