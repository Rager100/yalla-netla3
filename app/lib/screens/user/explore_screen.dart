import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:yalla_netla3/widgets/discovery.dart';
import 'package:yalla_netla3/widgets/outly.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

int _byRating(Place a, Place b) {
  final r = b.rating.compareTo(a.rating);
  return r != 0 ? r : b.reviewCount.compareTo(a.reviewCount);
}

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  VenueFilter filter = VenueFilter.all;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final ranked = [...app.places]..sort(_byRating);
    final recent = app.recentPlaces;
    final interest = recent.isEmpty ? null : recent.first.category;
    final suggested = ranked.where((p) => !recent.contains(p)).toList()
      ..sort((a, b) {
        final sa = a.category == interest, sb = b.category == interest;
        return sa == sb
            ? _byRating(a, b)
            : sa
                ? -1
                : 1;
      });
    final shown = ranked.where((p) => filter == VenueFilter.all || VenueFilter.of(p) == filter).toList();
    final areas = <String, Place>{};
    for (final p in ranked) {
      if (p.area.isNotEmpty && p.photos.isNotEmpty) areas.putIfAbsent(p.area, () => p);
    }
    final now = DateTime.now();
    final open = ranked.where((p) => openStatus(p.hours, now).isOpen).toList();
    final featured = ranked.where((p) => p.featured).toList();
    final sky = ranked.where((p) => p.moods.contains(Mood.night)).toList();
    final offers = app.offers;

    return Scaffold(
        body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
                onRefresh: app.loadPlaces,
                child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
                  SliverToBoxAdapter(
                      child: Padding(
                          padding: const EdgeInsets.fromLTRB(21, 10, 20, 6),
                          child: OutlyHeader(
                              heading: isEn ? 'Where to?' : 'وين نطلع؟', trailing: const SizedBox.shrink()))),
                  PinnedHeaderSliver(
                      child: ColoredBox(
                          color: AppColors.bg,
                          child: Padding(
                              padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                              child: Container(
                                  decoration: panel(radius: 30),
                                  child: InkWell(
                                      onTap: () => context.push('/search'),
                                      child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                          child: Row(children: [
                                            const Icon(Icons.search_rounded, size: 24),
                                            const SizedBox(width: 10),
                                            Expanded(
                                                child: Text(
                                                    isEn
                                                        ? 'Places to go, things to do, cafés…'
                                                        : 'مطاعم، كافيهات، أماكن ترفيه…',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: Txt.callout.copyWith(color: AppColors.secondary)))
                                          ]))))))),
                  SliverList.list(children: [
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                        child: InkWell(
                            onTap: () => context.go('/map'),
                            child: Row(children: [
                              const _MapThumb(),
                              const SizedBox(width: 16),
                              Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(isEn ? 'Explore nearby' : 'استكشف القريب', style: Txt.headline),
                                const SizedBox(height: 3),
                                Text(isEn ? 'Baghdad, Iraq' : 'بغداد، العراق', style: Txt.secondary)
                              ])),
                              const Icon(Icons.chevron_right, size: 25)
                            ]))),
                    if (recent.isNotEmpty) ...[
                      _Heading(isEn ? 'Recently viewed' : 'شفتها مؤخراً'),
                      SizedBox(
                          height: 86,
                          child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              itemCount: recent.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 16),
                              itemBuilder: (_, i) {
                                final p = recent[i];
                                return SizedBox(
                                    width: MediaQuery.sizeOf(context).width * .8,
                                    child: InkWell(
                                        onTap: () => context.push('/place/${p.id}'),
                                        child: Row(children: [
                                          _Photo(p, width: 68, height: 68),
                                          const SizedBox(width: 12),
                                          Expanded(
                                              child: Column(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                Text(p.name,
                                                    style: Txt.headline,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis),
                                                _Score(p),
                                                Text('${p.typeLabel} · ${p.area}',
                                                    style: Txt.footnote,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis)
                                              ]))
                                        ])));
                              }))
                    ],
                    if (app.placesLoading && ranked.isEmpty)
                      const Padding(padding: EdgeInsets.all(60), child: CupertinoActivityIndicator())
                    else if (app.placesError != null && ranked.isEmpty)
                      ErrorRetry(message: app.placesError!, onRetry: app.loadPlaces)
                    else ...[
                      if (offers.isNotEmpty) ...[
                        const SizedBox(height: 28),
                        Material(
                            color: lime,
                            child: InkWell(
                                onTap: () => showOfferSheet(context, offers.first),
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 14),
                                    child: Text(offers.first.title,
                                        textAlign: TextAlign.center,
                                        style: Txt.subhead
                                            .copyWith(color: Colors.black, fontWeight: FontWeight.w700))))),
                        Padding(
                            padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
                            child: Row(children: [
                              Icon(Icons.local_offer_outlined, size: 32, color: AppColors.accentInk),
                              const SizedBox(width: 12),
                              Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(isEn ? 'From places in Baghdad' : 'من أماكن بغداد', style: Txt.footnote),
                                Text(isEn ? 'Discover deals' : 'اكتشف العروض', style: Txt.title2)
                              ]))
                            ])),
                        _PhotoRail(items: [
                          for (final offer in offers)
                            (
                              app.placeById(offer.placeId),
                              offer.title,
                              app.placeById(offer.placeId)?.name ?? '',
                              () => showOfferSheet(context, offer)
                            )
                        ], size: .67)
                      ],
                      if (suggested.isNotEmpty) ...[
                        _Heading(isEn ? 'You might like' : 'يمكن تعجبك'),
                        _PhotoRail(items: [
                          for (final p in suggested.take(8))
                            (p, p.name, p.area, () => context.push('/place/${p.id}'))
                        ], size: .73),
                      ],
                      const SizedBox(height: 22),
                      const _AskCard(),
                      _Heading(isEn ? 'Explore Baghdad' : 'اكتشف بغداد', action: () => context.push('/search')),
                      Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: VenueCategories(
                              active: filter, onSelected: (value) => setState(() => filter = value))),
                      const SizedBox(height: 16),
                      if (shown.isEmpty)
                        Padding(
                            padding: const EdgeInsets.all(18),
                            child: Text(isEn ? 'No places in this category yet.' : 'ماكو أماكن بهالقسم بعد.',
                                style: Txt.secondary))
                      else
                        _VenueRail(key: ValueKey(filter), places: shown),
                      if (areas.isNotEmpty) ...[
                        _Heading(isEn ? 'Explore by neighbourhood' : 'طلعة حسب المنطقة'),
                        _PhotoRail(items: [
                          for (final entry in areas.entries)
                            (
                              entry.value,
                              entry.key,
                              isEn ? 'Baghdad' : 'بغداد',
                              () =>
                                  context.push(Uri(path: '/search', queryParameters: {'q': entry.key}).toString())
                            )
                        ], size: .73)
                      ],
                      for (final (title, list, route) in [
                        (
                          isEn ? 'Best restaurants' : 'أفضل المطاعم',
                          ranked.where((p) => p.category == PlaceCategory.restaurant).toList(),
                          '/search?cat=restaurant'
                        ),
                        (
                          isEn ? 'Coffee & brunch' : 'كافيهات وفطور',
                          ranked.where((p) => p.category == PlaceCategory.cafe).toList(),
                          '/search?cat=cafe'
                        ),
                        (isEn ? 'Open now' : 'مفتوح هسة', open, '/search?open=1'),
                        (isEn ? 'Weekend nights' : 'سهرة الويكند', sky, '/search?mood=night'),
                      ])
                        if (list.isNotEmpty) ...[
                          _Heading(title, action: () => context.push(route)),
                          _VenueRail(places: list)
                        ],
                      _Heading(isEn ? 'Explore by mood' : 'حسب مزاجك'),
                      ChipsRow(children: [
                        for (final m in Mood.values)
                          PillChip(
                              label: m.label, active: false, onTap: () => context.push('/search?mood=${m.name}'))
                      ]),
                      const SizedBox(height: 20),
                      _NextTripCard(fallback: featured.firstOrNull ?? ranked.firstOrNull),
                      if (app.events.isNotEmpty) ...[
                        _Heading(isEn ? 'This week' : 'فعاليات هالأسبوع'),
                        for (final e in app.events.take(4))
                          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 12), child: EventCard(event: e))
                      ],
                      const SizedBox(height: 20),
                      const _VideosCard(),
                      if (featured.isNotEmpty) ...[
                        _Heading(isEn ? 'Our picks' : 'اختياراتنا'),
                        _VenueRail(places: featured)
                      ],
                      _Heading(isEn ? 'Top rated' : 'الأعلى تقييماً', action: () => context.push('/search')),
                      for (int i = 0; i < ranked.length && i < 5; i++) PlaceRow(place: ranked[i], rank: i + 1)
                    ],
                    SizedBox(height: MediaQuery.paddingOf(context).bottom + 28)
                  ])
                ]))));
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, {this.action});
  final String title;
  final VoidCallback? action;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 25, 20, 12),
      child: Row(children: [
        Expanded(child: Text(title, style: Txt.title2)),
        if (action != null)
          InkWell(
              onTap: action,
              child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(isEn ? 'View All' : 'شوف الكل',
                      style: Txt.footnote.copyWith(
                          decoration: TextDecoration.underline,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accentInk))))
      ]));
}

class _MapThumb extends StatelessWidget {
  const _MapThumb();
  @override
  Widget build(BuildContext context) => ClipRRect(
      borderRadius: BorderRadius.circular(9),
      child: SizedBox.square(
          dimension: 66,
          child: ColoredBox(
              color: AppColors.isDark ? const Color(0xff323c50) : const Color(0xffeae2d4),
              child: Stack(alignment: Alignment.center, children: [
                for (final (x, y, angle, w) in [
                  (-10.0, 2.0, .74, 3.0),
                  (6.0, 1.0, -.98, 4.0),
                  (-12.0, 19.0, .12, 2.0),
                  (0.0, -19.0, .34, 3.0),
                  (20.0, -4.0, .61, 9.0)
                ])
                  Transform.translate(
                      offset: Offset(x, y),
                      child: Transform.rotate(
                          angle: angle,
                          child: Container(
                              width: 110, height: w, color: w == 9 ? const Color(0xff82b8df) : Colors.white54))),
                Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                        color: AppColors.me,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: const [BoxShadow(color: Color(0x443e88ff), spreadRadius: 9)]))
              ]))));
}

class _Photo extends StatelessWidget {
  const _Photo(this.p, {this.width, this.height});
  final Place? p;
  final double? width, height;
  @override
  Widget build(BuildContext context) => SizedBox(
      width: width,
      height: height,
      child: Stack(fit: StackFit.expand, children: [
        PlaceImage(url: p?.photos.firstOrNull, fallback: p?.color, radius: 12),
        if (p?.photos.isEmpty ?? true)
          Center(child: Icon(p?.category.icon ?? Icons.local_offer_outlined, color: AppColors.accentInk, size: 32))
      ]));
}

class _PhotoRail extends StatelessWidget {
  const _PhotoRail({required this.items, required this.size});
  final List<(Place?, String, String, VoidCallback)> items;
  final double size;
  @override
  Widget build(BuildContext context) {
    final side = (MediaQuery.sizeOf(context).width * size).clamp(200.0, 350.0);
    return SizedBox(
        height: side,
        child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (_, i) {
              final (place, title, subtitle, tap) = items[i];
              return InkWell(
                  onTap: tap,
                  child: SizedBox(
                      width: side,
                      child: Stack(fit: StackFit.expand, children: [
                        _Photo(place),
                        DecoratedBox(
                            decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Colors.transparent, Color(0x22000000), Color(0xdd000000)]))),
                        PositionedDirectional(
                            start: 18,
                            end: 15,
                            bottom: 18,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Txt.title2.copyWith(color: Colors.white)),
                              const SizedBox(height: 5),
                              Text(subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Txt.subhead.copyWith(color: Colors.white))
                            ]))
                      ])));
            }));
  }
}

class _Score extends StatelessWidget {
  const _Score(this.place);
  final Place place;
  @override
  Widget build(BuildContext context) => place.reviewCount == 0
      ? Text(isEn ? 'New' : 'جديد', style: Txt.caption)
      : FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(place.rating.toStringAsFixed(1), style: Txt.footnote),
            const SizedBox(width: 4),
            for (var n = 1; n <= 5; n++)
              Padding(
                  padding: const EdgeInsetsDirectional.only(end: 2),
                  child: Icon(place.rating.round() >= n ? Icons.circle : Icons.circle_outlined,
                      size: 13, color: AppColors.isDark ? lime : AppColors.accentInk)),
            Text(' (${formatCount(place.reviewCount)})', style: Txt.footnote)
          ]));
}

class _VenueRail extends StatelessWidget {
  const _VenueRail({super.key, required this.places});
  final List<Place> places;
  @override
  Widget build(BuildContext context) {
    final width = (MediaQuery.sizeOf(context).width * .52).clamp(164.0, 270.0);
    final h = width * 1.31;
    return SizedBox(
        height: h + MediaQuery.textScalerOf(context).scale(104),
        child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: places.length,
            separatorBuilder: (_, __) => const SizedBox(width: 14),
            itemBuilder: (_, i) {
              final p = places[i];
              return SizedBox(
                  width: width,
                  child: InkWell(
                      onTap: () => context.push('/place/${p.id}'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Stack(children: [
                          _Photo(p, width: width, height: h),
                          PositionedDirectional(top: 6, end: 6, child: VenueSave(p))
                        ]),
                        const SizedBox(height: 9),
                        Text(p.name, style: Txt.headline, maxLines: 2, overflow: TextOverflow.ellipsis),
                        _Score(p),
                        Text('${p.price} · ${p.typeLabel} · ${p.area}',
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: Txt.footnote)
                      ])));
            }));
  }
}

/// Entry to the videos feed.
class _VideosCard extends StatelessWidget {
  const _VideosCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
      child: Tappable(
        label: tr('فيديوهات من الأماكن'),
        onTap: () => context.push('/videos'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(color: AppColors.label, borderRadius: BorderRadius.circular(16)),
          child: Row(
            children: [
              Icon(AppIcons.play_rectangle, size: 24, color: AppColors.onLabel),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('فيديوهات من الأماكن'),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.onLabel)),
                    Text(tr('شوف المكان قبل لا تروح، من الناس اللي راحوا'),
                        style: TextStyle(fontSize: 13, color: AppColors.onLabel.withValues(alpha: 0.75))),
                  ],
                ),
              ),
              Icon(AppIcons.right_chevron, size: 16, color: AppColors.onLabel),
            ],
          ),
        ),
      ),
    );
  }
}

/// Entry to the assistant: ask in plain Iraqi Arabic.
class _AskCard extends StatelessWidget {
  const _AskCard();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
      child: Tappable(
        label: isEn ? 'Ask Outly' : 'اسأل Outly',
        onTap: () => context.push('/ask'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: AppColors.accentTint, borderRadius: BorderRadius.circular(16)),
          child: Row(
            children: [
              Icon(AppIcons.sparkles, size: 22, color: AppColors.accentInk),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(isEn ? 'Ask Outly' : 'اسأل Outly',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(tr('«اريد كافيه هادي بيه واي فاي ومفتوح هسة»'),
                        style: Txt.footnote, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              Icon(AppIcons.right_chevron, size: 16, color: AppColors.accentInk),
            ],
          ),
        ),
      ),
    );
  }
}

/// Photo hero for the next planned trip (or an invitation to plan one).
class _NextTripCard extends StatefulWidget {
  const _NextTripCard({required this.fallback});

  /// Whose photo to show when there is no trip.
  final Place? fallback;

  @override
  State<_NextTripCard> createState() => _NextTripCardState();
}

class _NextTripCardState extends State<_NextTripCard> {
  Future<List<Trip>>? _trips;
  bool? _wasSignedIn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = context.watch<AppState>().signedIn;
    if (_wasSignedIn != signedIn) {
      _wasSignedIn = signedIn;
      _trips = signedIn ? repoOf(context).trips().catchError((_) => const <Trip>[]) : Future.value(const <Trip>[]);
    }
  }

  String _when(DateTime d) {
    final days = dateOnly(d).difference(dateOnly(DateTime.now())).inDays;
    if (days == 0) return tr('اليوم');
    if (days == 1) return tr('باچر');
    return formatDate(d);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return FutureBuilder<List<Trip>>(
      future: _trips,
      builder: (context, snap) {
        final today = dateOnly(DateTime.now());
        final upcoming = (snap.data ?? const <Trip>[]).where((t) => !t.date.isBefore(today)).toList()
          ..sort((a, b) => a.date.compareTo(b.date));
        final next = upcoming.isEmpty ? null : upcoming.first;
        final stops =
            next == null ? const <Place>[] : next.placeIds.map(app.placeById).whereType<Place>().toList();
        final cover = stops.isNotEmpty ? stops.first : widget.fallback;
        final all = cover?.photos ?? const <String>[];
        // With no trip, show another photo than the one in the carousel below.
        final photos = next == null && all.length > 1 ? all.sublist(1) : all;

        final kicker = next == null ? tr('طلعة جديدة') : trf('طلعتك الجاية · {0}', [(_when(next.date))]);
        final title = next == null ? tr('خطط طلعتك الجاية') : next.title;
        final sub =
            next == null ? tr('اختار أماكن بالترتيب وخلّي الخطة جاهزة') : stops.map((p) => p.name).join(tr('، '));

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
          child: Tappable(
            label: trf('{0}، {1}', [kicker, title]),
            onTap: () => context.go('/trips'),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 190,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PlaceImage(
                        url: photos.isEmpty ? null : photos.first, fallback: cover?.color ?? AppColors.accent),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          stops: [0, 0.6, 1],
                          colors: [Color(0xD9000000), Color(0x40000000), Color(0x0D000000)],
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 12,
                      end: 12,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
                        child: Icon(AppIcons.right_chevron, size: 17, color: AppColors.label),
                      ),
                    ),
                    PositionedDirectional(
                      start: 16,
                      end: 16,
                      bottom: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration:
                                BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              kicker,
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.onAccent),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, color: Color(0xE6FFFFFF)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
