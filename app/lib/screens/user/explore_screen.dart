import '../../widgets/glass_surface.dart';
import 'package:yalla_netla3/widgets/app_motion.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../l10n/copy.dart';
import '../../l10n/tr.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_icons.dart';
import '../../theme/yalla_theme.dart';
import '../../utils/logic.dart';
import '../../widgets/discovery.dart';
import '../../widgets/outly.dart';
import '../../widgets/yalla_sheets.dart';
import '../../widgets/yalla_widgets.dart';
import '../admin/edit_mode.dart';
import '../venue/venue_photos.dart' show pickPicture;

part 'home_edit.dart';
part 'home_layout.dart';

const _edge = EdgeInsets.symmetric(horizontal: 14);
const _citron = Color(0xffe5ff56);
const _shade = DecoratedBox(
    decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Color(0x20010922), Color(0xee010922)],
            stops: [0, .36, 1])));

/// A stop worth planning an evening around, unlike a pharmacy or a salon.
bool goingOut(Place p) => p.category != PlaceCategory.health_beauty;

/// Ranking needs ratings. Until a few places have them, the row is only a suggestion.
bool hasRatings(List<Place> places) =>
    places.where((p) => p.reviewCount > 0).length >= places.length.clamp(1, 3);
String topTitle(List<Place> places) => hasRatings(places)
    ? (isEn ? 'Top rated' : 'الأعلى تقييماً')
    : (isEn ? 'Places to try' : 'أماكن تستاهل الزيارة');

int _byRating(Place a, Place b) {
  final r = b.rating.compareTo(a.rating);
  if (r != 0) return r;
  final reviews = b.reviewCount.compareTo(a.reviewCount);
  if (reviews != 0) return reviews;
  if (a.featured != b.featured) return a.featured ? -1 : 1;
  // Places to go out come before pharmacies and salons.
  if (goingOut(a) != goingOut(b)) return goingOut(a) ? -1 : 1;
  return a.id.compareTo(b.id);
}

/// The dashboard controls discovery order. A ranked list still uses ratings,
/// and a visitor who shares a location gets nearest-first results.
int homeVenueOrder(Place a, Place b) {
  final position = (a.sortOrder ?? 1 << 32).compareTo(b.sortOrder ?? 1 << 32);
  if (position != 0) return position;
  if (a.featured != b.featured) return a.featured ? -1 : 1;
  return _byRating(a, b);
}

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _scroll = ScrollController();
  LatLng? _me;
  bool _locating = false;
  String? _area;
  PlaceCategory? _choice;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        if (mounted) toast(context, isEn ? 'Choose a neighbourhood instead' : 'اختار منطقتك من قائمة بغداد');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
          locationSettings:
              const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 10)));
      if (mounted)
        setState(() {
          _me = LatLng(pos.latitude, pos.longitude);
          _area = null;
        });
    } catch (_) {
      if (mounted) toast(context, isEn ? 'Location unavailable' : 'ما گدرنا نحدد موقعك هسه');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _chooseArea(List<String> areas) {
    showAppSheet<void>(context,
        title: isEn ? 'Baghdad' : 'بغداد',
        builder: (sheet) => Column(children: [
              ListTile(
                  leading: const Icon(Icons.my_location),
                  title: Text(isEn ? 'Use my location' : 'حدد موقعي'),
                  onTap: () {
                    Navigator.pop(sheet);
                    _locate();
                  }),
              for (final area in <String?>[null, ...areas])
                ListTile(
                    title: Text(area ?? (isEn ? 'All Baghdad' : 'كل بغداد')),
                    trailing: area == _area && _me == null ? const Icon(Icons.check) : null,
                    onTap: () {
                      Navigator.pop(sheet);
                      setState(() {
                        _area = area;
                        _me = null;
                      });
                    })
            ]));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final ranked = [...app.places]..sort(_byRating);
    final areas = <String, Place>{};
    for (final p in ranked) {
      if (p.area.isNotEmpty && (areas[p.area]?.photos.isEmpty ?? true)) areas[p.area] = p;
    }
    final me = _me;
    final local = ranked.where((p) => _area == null || p.area == _area).toList()..sort(homeVenueOrder);
    final nearby = local.where((p) => _choice == null || p.category == _choice).toList();
    if (me != null) {
      const distance = Distance();
      double meters(Place p) => p.hasLocation ? distance(me, LatLng(p.lat!, p.lng!)) : double.infinity;
      nearby.sort((a, b) {
        final distanceOrder = meters(a).compareTo(meters(b));
        return distanceOrder == 0 ? homeVenueOrder(a, b) : distanceOrder;
      });
    }
    final events = app.events.where((e) => app.placeById(e.placeId) != null).toList();

    final editing = app.editing;
    final layout = HomeLayout(app.homeSettings, all: editing);
    // A choice, a neighbourhood or a location takes over from the cards fixed in "nearby".
    final filtered = !editing && (_choice != null || _area != null || me != null);
    final areaTitle = _area ?? (isEn ? 'Baghdad' : 'بغداد');
    final nearTitle =
        me != null ? (isEn ? 'Near you' : 'قريب عليك') : (isEn ? 'In $areaTitle' : 'أماكن بـ$areaTitle');
    final choices = <(PlaceCategory?, IconData, String)>[
      (null, Icons.nightlight_outlined, isEn ? 'Tonight' : 'سهرة'),
      (PlaceCategory.cafe, Icons.local_cafe_outlined, isEn ? 'Coffee' : 'قهوة'),
      (PlaceCategory.restaurant, Icons.restaurant, isEn ? 'Dinner' : 'عشاء'),
      (PlaceCategory.entertainment, Icons.sports_soccer, isEn ? 'Play' : 'لعب')
    ];
    return Scaffold(
        body: SafeArea(
            bottom: false,
            child: RefreshIndicator.adaptive(
                onRefresh: () async {
                  await app.loadPlaces();
                  if (context.mounted && app.placesError != null && app.places.isNotEmpty) {
                    toast(context, app.placesError!);
                  }
                },
                child: CustomScrollView(
                    controller: _scroll,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                          child: Padding(
                              padding: _edge,
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                OutlyHeader(
                                    logoLeft: true,
                                    trailing: const SizedBox.shrink(),
                                    beforeBell: ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 145),
                                        child: TextButton(
                                            onPressed: () => _chooseArea(areas.keys.toList()..sort()),
                                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                                              Icon(me != null ? Icons.my_location : Icons.location_on,
                                                  size: 18, color: AppColors.accentInk),
                                              Flexible(
                                                  child: Text(
                                                      me != null ? (isEn ? 'Nearby' : 'موقعي') : areaTitle,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis)),
                                              const Icon(Icons.expand_more, size: 17)
                                            ])))),
                                const SizedBox(height: 8),
                                Stack(children: [
                                  PositionedDirectional(
                                      end: 4,
                                      bottom: 1,
                                      child: Transform.rotate(
                                          angle: -.05,
                                          child:
                                              Container(width: 78, height: 3, color: AppColors.accentInk))),
                                  Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(
                                          layout.headline ??
                                              (isEn ? 'Where to tonight?' : 'وين نطلع الليلة؟'),
                                          style: Txt.largeTitle))
                                ]),
                                if (editing)
                                  EditPill(isEn ? 'Title and search hint' : 'العنوان وعبارة البحث',
                                      () => _editTop(context)),
                              ]))),
                      PinnedHeaderSliver(
                          child: Padding(
                              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                              child: GlassSurface(
                                  dense: true,
                                  child: Row(children: [
                                    Expanded(
                                        child: InkWell(
                                      onTap: () => context.push('/search'),
                                      child: Padding(
                                          padding: const EdgeInsetsDirectional.only(start: 16, top: 12, bottom: 12),
                                          child: Row(children: [
                                            const Icon(Icons.search_rounded),
                                            const SizedBox(width: 8),
                                            Expanded(
                                                child: Text(
                                                    layout.searchHint ??
                                                        (isEn
                                                            ? 'Find a place or event'
                                                            : 'دوّر على مكان أو فعالية'),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: Txt.secondary)),
                                          ])))),
                                  ])))),
                      SliverList.list(children: [
                        Padding(
                            padding: _edge,
                            child: Row(children: [
                              for (final (cat, icon, label) in choices)
                                Expanded(
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 2),
                                        child: OutlinedButton(
                                            onPressed: () => setState(() => _choice = cat),
                                            style: OutlinedButton.styleFrom(
                                                backgroundColor:
                                                    _choice == cat ? AppColors.accent : AppColors.glass,
                                                foregroundColor:
                                                    _choice == cat ? Colors.white : AppColors.label,
                                                side: BorderSide(
                                                    color: _choice == cat
                                                        ? AppColors.accent
                                                        : AppColors.separator),
                                                padding: const EdgeInsets.symmetric(horizontal: 6)),
                                            child: FittedBox(
                                                child: Row(mainAxisSize: MainAxisSize.min, children: [
                                              Icon(icon, size: 18),
                                              const SizedBox(width: 5),
                                              Text(label, style: const TextStyle(fontWeight: FontWeight.bold))
                                            ])))))
                            ])),
                        const SizedBox(height: 12),
                        if (app.placesLoading && ranked.isEmpty)
                          const Padding(padding: EdgeInsets.all(60), child: CupertinoActivityIndicator())
                        else if (app.placesError != null && ranked.isEmpty)
                          ErrorRetry(message: app.placesError!, onRetry: app.loadPlaces)
                        else ...[
                          for (final (i, row) in layout.rows.indexed) ...[
                            if (editing)
                              _RowBar(
                                  key: ValueKey('edit ${row.id}'),
                                  row: row,
                                  first: i == 0,
                                  last: i == layout.rows.length - 1),
                            if (!row.visible)
                              const SizedBox.shrink()
                            else if (row.cards.isNotEmpty &&
                                !(filtered && row.id == 'nearby') &&
                                (row.id != 'offers' || app.editing || _hasLiveOffer(row, app)))
                              HomeCards(key: ValueKey(row.id), row: row)
                            else
                              ...switch (row.id) {
                                'plans' => <Widget>[
                                    if (nearby.any(goingOut))
                                      SectionReveal(
                                          key: ValueKey((_choice, _area, me)),
                                          child: _Plans(
                                              key: ValueKey((_choice, _area, me)),
                                              label: row.title,
                                              options: nearby.where(goingOut).toList(),
                                              local: local.where(goingOut).toList(),
                                              choice: _choice)),
                                  ],
                                'nearby' => <Widget>[
                                    _Heading(row.cards.isNotEmpty ? nearTitle : row.label(nearTitle),
                                        action: nearby.isEmpty
                                            ? null
                                            : () => _showPlaces(context,
                                                row.cards.isNotEmpty ? nearTitle : row.label(nearTitle), nearby),
                                        leading: IconButton(
                                            tooltip: isEn ? 'Find nearby' : 'حدد موقعي',
                                            onPressed: _locating ? null : _locate,
                                            icon: _locating
                                                ? const CupertinoActivityIndicator()
                                                : Icon(Icons.my_location,
                                                    size: 19, color: AppColors.accentInk))),
                                    if (nearby.isEmpty)
                                      EmptyNote(isEn ? 'No matching places yet' : 'ماكو أماكن بهالاختيار هسه')
                                    else
                                      _Venues(key: ValueKey((_area, _choice, me)), places: nearby, me: me),
                                  ],
                                'events' => <Widget>[
                                    if (events.isNotEmpty) ...[
                                      _Heading(row.label(isEn ? 'What’s on in Baghdad?' : 'شنو صاير ببغداد؟'),
                                          action: () => _showEvents(context, events)),
                                      _Events(events)
                                    ],
                                  ],
                                'moods' => <Widget>[
                                    if (ranked.isNotEmpty) ...[
                                      _Heading(row.label(isEn ? 'Pick a mood' : 'طلعتك على مزاجك')),
                                      _Moods(ranked)
                                    ],
                                  ],
                                'offers' => <Widget>[
                                    if (app.offers.isNotEmpty) _Banner(title: row.title, offers: app.offers),
                                  ],
                                'top' => <Widget>[
                                    if (ranked.isNotEmpty) ...[
                                      _Heading(row.label(topTitle(ranked)),
                                          action: () => context.push('/search')),
                                      _Venues(places: ranked, ranked: hasRatings(ranked))
                                    ],
                                  ],
                                'areas' => <Widget>[
                                    if (areas.isNotEmpty) ...[
                                      _Heading(row.label(isEn ? 'Explore Baghdad' : 'اكتشف مناطق بغداد')),
                                      _Areas(areas.entries.toList())
                                    ],
                                  ],
                                'recent' => <Widget>[
                                    ListenableBuilder(
                                        listenable: app.recentChanges,
                                        builder: (_, __) {
                                          final recent = app.recentPlaces;
                                          if (recent.isEmpty) return const SizedBox.shrink();
                                          return Column(
                                              crossAxisAlignment: CrossAxisAlignment.stretch,
                                              children: [
                                                _Heading(
                                                    row.label(isEn ? 'Recently viewed' : 'شفتها مؤخراً')),
                                                _Venues(places: recent)
                                              ]);
                                        }),
                                  ],
                                'ask' => <Widget>[
                                    _Banner(title: row.title),
                                  ],
                                _ => <Widget>[HomeCards(row: row)],
                              },
                          ],
                          if (editing) const _HomeTools(),
                          TextButton.icon(
                              onPressed: () => _scroll.animateTo(0,
                                  duration: const Duration(milliseconds: 420), curve: Curves.easeOut),
                              icon: const Icon(Icons.arrow_upward),
                              label: Text(isEn ? 'Back to top' : 'ارجع لفوك'))
                        ],
                        SizedBox(height: MediaQuery.paddingOf(context).bottom + 16)
                      ])
                    ]))));
  }
}

void _showPlaces(BuildContext context, String title, List<Place> places) {
  showAppSheet<void>(context,
      title: title,
      builder: (ctx) => Column(children: [
            for (final p in places)
              PlaceRow(
                  place: p,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  onTap: () {
                    Navigator.pop(ctx);
                    context.push('/place/${p.id}');
                  })
          ]));
}

void _showEvents(BuildContext context, List<CityEvent> items) {
  showAppSheet<void>(context,
      title: isEn ? 'Baghdad events' : 'فعاليات بغداد',
      builder: (_) => Column(children: [
            for (final e in items)
              Padding(padding: const EdgeInsets.only(bottom: 12), child: EventCard(event: e))
          ]));
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, {this.action, this.leading});
  final String title;
  final VoidCallback? action;
  final Widget? leading;
  @override
  Widget build(BuildContext context) {
    final heading = Text(title, style: Txt.title2);
    final controls = [
      if (leading != null) leading!,
      if (action != null)
        TextButton(
          onPressed: action,
          style: TextButton.styleFrom(foregroundColor: AppColors.accentInk),
          child: Text(isEn ? 'View all →' : 'عرض الكل  ←'),
        )
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: LayoutBuilder(builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        if (controls.isNotEmpty && box.maxWidth < 275 * scale) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            heading,
            Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: controls),
          ]);
        }
        return Row(children: [Expanded(child: heading), ...controls]);
      }),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo(this.p);
  final Place p;
  @override
  Widget build(BuildContext context) => p.photos.isEmpty
      ? Stack(fit: StackFit.expand, children: [
          PlaceImage(url: null, fallback: p.color),
          Center(child: Icon(p.category.icon, size: 35, color: AppColors.accentInk))
        ])
      : PlaceImage(url: p.photos.first, fallback: p.color);
}

class _Plans extends StatefulWidget {
  final String? label;
  final List<Map>? manual;
  const _Plans(
      {super.key, this.manual, this.label, required this.options, required this.local, required this.choice});
  final List<Place> options, local;
  final PlaceCategory? choice;
  @override
  State<_Plans> createState() => _PlansState();
}

class _PlansState extends State<_Plans> {
  int page = 0;
  @override
  Widget build(BuildContext context) {
    // Prefer a dinner stop, then pair with a different venue in the same neighbourhood.
    final firsts =
        widget.manual == null && widget.choice == null && !widget.options.any((p) => p.sortOrder != null)
            ? [
                ...widget.options.where((p) => p.category == PlaceCategory.restaurant),
                ...widget.options.where((p) => p.category != PlaceCategory.restaurant)
              ]
            : widget.options;
    final count = widget.manual?.length ?? firsts.length.clamp(1, 3);
    return Column(children: [
      SizedBox(
          height: (MediaQuery.sizeOf(context).width * .63).clamp(222.0, 330.0) +
              (MediaQuery.textScalerOf(context).scale(110) - 110).clamp(0.0, 220.0),
          child: PageView.builder(
              itemCount: count,
              onPageChanged: (p) => setState(() => page = p),
              itemBuilder: (_, i) {
                final p = firsts[i];
                final others =
                    widget.local.where((v) => v.area == p.area && v.id != p.id && v.category != p.category);
                final plan = widget.manual?[i];
                final stops = <_PlanStop>[];
                if (plan == null) {
                  final second =
                      others.where((v) => v.category == PlaceCategory.cafe).firstOrNull ?? others.firstOrNull;
                  stops.add(_PlanStop(p));
                  if (second != null) stops.add(_PlanStop(second));
                } else {
                  stops.addAll(_planStops(plan, context.read<AppState>()));
                }
                final itinerary = _isItinerary(stops);
                final title = (plan == null ? null : _text(plan, 'title')) ??
                    (p.area.isEmpty || p.area == 'بغداد' || p.area == 'Baghdad'
                        ? (isEn ? 'Baghdad nights' : 'ليلة ببغداد')
                        : (isEn ? 'An evening in ${p.area}' : 'سهرة في ${p.area}'));
                void open() => _openItinerary(context, title, stops);
                return GestureDetector(
                    onTap: open,
                    child: Padding(
                        padding: _edge,
                        child: Material(
                            borderRadius: BorderRadius.circular(22),
                            clipBehavior: Clip.antiAlias,
                            color: AppColors.accent,
                            child: Stack(fit: StackFit.expand, children: [
                              _Photo(p),
                              _shade,
                              PositionedDirectional(
                                  top: 12,
                                  start: 14,
                                  end: 62,
                                  child: Align(
                                      alignment: AlignmentDirectional.centerStart,
                                      child: Container(
                                          decoration: BoxDecoration(
                                              color: Colors.black45, borderRadius: BorderRadius.circular(24)),
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                          child: Text(
                                              [
                                                widget.label ??
                                                    (isEn ? '✦  Tonight’s plan' : '✦  خطة الليلة'),
                                                if (stops.length > 2) _countLabel(stops.length)
                                              ].join('  ·  '),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  color: Colors.white, fontWeight: FontWeight.bold))))),
                              PositionedDirectional(top: 10, end: 10, child: VenueSave(p, overlay: true)),
                              PositionedDirectional(
                                  bottom: 13,
                                  start: 14,
                                  end: 14,
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(title,
                                        style: Txt.title1.copyWith(color: Colors.white),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                    const SizedBox(height: 5),
                                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                      Expanded(
                                          child:
                                              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                        for (final stop in stops.take(2))
                                          Row(children: [
                                            const Icon(Icons.circle, size: 7, color: Colors.white),
                                            const SizedBox(width: 7),
                                            Flexible(
                                                child: Text(stop.summary,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 14,
                                                        height: 1.6,
                                                        fontWeight: FontWeight.w600)))
                                          ])
                                      ])),
                                      const SizedBox(width: 6),
                                      Flexible(
                                          child: FilledButton(
                                              onPressed: open,
                                              style: FilledButton.styleFrom(
                                                  backgroundColor: _citron,
                                                  foregroundColor: Colors.black,
                                                  padding: const EdgeInsets.symmetric(horizontal: 14)),
                                              child: FittedBox(
                                                  child: Text(
                                                      !itinerary
                                                          ? (isEn ? 'View venue →' : 'شوف المكان ←')
                                                          : isEn
                                                              ? 'View plan →'
                                                              : 'شوف الخطة  ←',
                                                      style: const TextStyle(fontWeight: FontWeight.w800)))))
                                    ])
                                  ]))
                            ]))));
              })),
      if (count > 1)
        Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (int i = 0; i < count; i++)
                if ((i - page.clamp(3, count < 7 ? 3 : count - 4)).abs() <= 3)
                  AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == page.clamp(0, count - 1) ? 19 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          color: i == page.clamp(0, count - 1) ? AppColors.accentInk : AppColors.border))
            ]))
    ]);
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.count, required this.height, required this.width, required this.builder});
  final int count;
  final double height, width;
  final IndexedWidgetBuilder builder;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: height,
      child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: _edge,
          itemCount: count,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (ctx, i) => SizedBox(width: width, child: builder(ctx, i))));
}

class _Venues extends StatelessWidget {
  const _Venues({super.key, required this.places, this.me, this.ranked = false, this.manual = false});
  final bool manual;
  final List<Place> places;
  final LatLng? me;
  final bool ranked;
  @override
  Widget build(BuildContext context) {
    final width = ((MediaQuery.sizeOf(context).width - (ranked ? 56 : 38)) / 2).clamp(130.0, 240.0);
    final h = ranked ? width : width * .69;
    return _Rail(
        count: manual ? places.length : places.take(10).length,
        width: width,
        height: h + 10 + MediaQuery.textScalerOf(context).scale(49),
        builder: (_, i) {
          final p = places[i];
          return InkWell(
              onTap: () => context.push('/place/${p.id}'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                        height: h,
                        child: Stack(fit: StackFit.expand, children: [
                          _Photo(p),
                          PositionedDirectional(end: 3, top: 3, child: VenueSave(p, overlay: true)),
                          if (ranked)
                            PositionedDirectional(
                                start: 8,
                                top: 8,
                                child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                    decoration:
                                        BoxDecoration(color: _citron, borderRadius: BorderRadius.circular(8)),
                                    child:
                                        Text('${i + 1}', style: Txt.headline.copyWith(color: Colors.black))))
                        ]))),
                const SizedBox(height: 5),
                Text(p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Txt.name),
                Row(children: [
                  Icon(Icons.star_rounded, color: AppColors.star, size: 17),
                  Text(p.reviewCount == 0 ? (isEn ? 'New' : 'جديد') : p.rating.toStringAsFixed(1),
                      style: Txt.footnote),
                  const SizedBox(width: 7),
                  Icon(Icons.location_on_outlined, color: AppColors.secondary, size: 14),
                  Expanded(
                      child: Text(venueDistance(p, me),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: Txt.caption))
                ])
              ]));
        });
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.place, this.title, this.onTap, {this.sub, this.badge});
  final Place place;
  final String title;
  final VoidCallback onTap;
  final String? sub;
  final Widget? badge;
  @override
  Widget build(BuildContext context) => Tappable(
      onTap: onTap,
      child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(fit: StackFit.expand, children: [
            _Photo(place),
            _shade,
            if (badge != null) PositionedDirectional(top: 10, start: 10, child: badge!),
            if (badge != null) PositionedDirectional(top: 6, end: 6, child: VenueSave(place, overlay: true)),
            PositionedDirectional(
                bottom: 12,
                start: 10,
                end: 10,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(title,
                          style: Txt.title1.copyWith(fontSize: sub == null ? 19 : 24, color: Colors.white))),
                  if (sub != null)
                    Text(sub!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white))
                ]))
          ])));
}

class _Events extends StatelessWidget {
  const _Events(this.events);
  final List<CityEvent> events;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final width = (MediaQuery.sizeOf(context).width * .86).clamp(245.0, 450.0);
    return _Rail(
        count: events.length,
        height: width * .54,
        width: width,
        builder: (_, i) {
          final e = events[i];
          final p = app.placeById(e.placeId)!;
          return _Tile(p, e.title, () => _showEvents(context, [e]),
              sub: '${p.area}  ·  ${eventWhen(e.startsAt)}',
              badge: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(10)),
                  child: Text(formatDate(e.startsAt, withDay: false),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))));
        });
  }
}

class _Moods extends StatelessWidget {
  const _Moods(this.places);
  final List<Place> places;
  @override
  Widget build(BuildContext context) {
    final groups = [
      (copy('home.moods.cafe'), places.where((p) => p.category == PlaceCategory.cafe).toList()),
      (
        copy('home.moods.friends'),
        places.where((p) => p.moods.contains(Mood.youth) || p.category == PlaceCategory.restaurant).toList()
      ),
      (copy('home.moods.play'), places.where((p) => p.category == PlaceCategory.entertainment).toList())
    ];
    return Padding(
        padding: _edge,
        child: SizedBox(
            height: (MediaQuery.sizeOf(context).width * .34).clamp(112.0, 192.0),
            child: Row(children: [
              for (final (label, group) in groups)
                if (group.isNotEmpty)
                  Expanded(
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: _Tile(group.first, label, () => _showPlaces(context, label, group))))
            ])));
  }
}

class _Areas extends StatelessWidget {
  const _Areas(this.items);
  final List<MapEntry<String, Place>> items;
  @override
  Widget build(BuildContext context) {
    final width = ((MediaQuery.sizeOf(context).width - 38) / 2).clamp(130.0, 240.0);
    return _Rail(
        count: items.length,
        height: width * .63,
        width: width,
        builder: (_, i) {
          final item = items[i];
          return _Tile(item.value, item.key,
              () => context.push(Uri(path: '/search', queryParameters: {'q': item.key}).toString()));
        });
  }
}

class _Banner extends StatelessWidget {
  final String? title;
  const _Banner({this.offers, this.title});
  final List<Offer>? offers;
  @override
  Widget build(BuildContext context) {
    final deals = offers != null;
    final ink = deals ? Colors.white : const Color(0xff061547);
    return Container(
        margin: const EdgeInsets.fromLTRB(14, 20, 14, 0),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
                colors: deals
                    ? const [Color(0xff003bfa), Color(0xff071c97)]
                    : const [Color(0xffd5e5ff), Color(0xffeff5ff)])),
        child: Row(children: [
          Expanded(
              flex: 2,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                    title ??
                        (deals
                            ? (isEn ? 'Your offers' : 'عروض إلك')
                            : (isEn ? 'Still deciding?' : 'بعدك محتار؟')),
                    style: Txt.title2.copyWith(color: ink)),
                Text(
                    copy(deals ? 'home.offers.text' : 'home.ask.text'),
                    style: Txt.subhead.copyWith(color: ink)),
                FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: deals ? _citron : AppColors.accent,
                        foregroundColor: deals ? Colors.black : Colors.white),
                    onPressed: () {
                      if (!deals) {
                        context.go('/ask');
                        return;
                      }
                      showAppSheet<void>(context,
                          title: isEn ? 'Offers' : 'عروض إلك',
                          builder: (_) => Column(children: [
                                for (final o in offers!)
                                  Padding(
                                      padding: const EdgeInsets.only(bottom: 10),
                                      child: OfferCard(offer: o, width: double.infinity))
                              ]));
                    },
                    child: Text(copy(deals ? 'home.offers.button' : 'home.ask.button')))
              ])),
          Expanded(
              child: FittedBox(
                  child: Stack(alignment: Alignment.center, children: [
            Transform.rotate(
                angle: .21,
                child: Icon(deals ? Icons.confirmation_number_rounded : Icons.map_rounded,
                    size: 94, color: deals ? Colors.white38 : Colors.lightBlue.shade200)),
            Transform.rotate(
                angle: -.22,
                child: Icon(deals ? Icons.percent_rounded : Icons.location_on_rounded,
                    size: 65, color: deals ? _citron : AppColors.accent))
          ])))
        ]));
  }
}
