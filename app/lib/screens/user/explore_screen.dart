import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_map.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

int _byRating(Place a, Place b) {
  final r = b.rating.compareTo(a.rating);
  return r != 0 ? r : b.reviewCount.compareTo(a.reviewCount);
}

/// Home: search, categories, the next trip, then photo-led sections.
class ExploreScreen extends StatelessWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final places = app.places;
    final ranked = [...places]..sort(_byRating);
    final featured = places.where((p) => p.featured).toList();
    final restaurants = ranked.where((p) => p.category == PlaceCategory.restaurant).toList();
    final cafes = ranked.where((p) => p.category == PlaceCategory.cafe).toList();
    final night = ranked.where((p) => p.moods.contains(Mood.night)).toList();
    final now = DateTime.now();
    final openNow = ranked.where((p) => openStatus(p.hours, now).isOpen).toList();

    return LargeTitlePage(
      title: tr('وين نطلع؟'),
      trailing: _PointsPill(points: app.profile?.points),
      onRefresh: app.loadPlaces,
      children: [
        const SizedBox(height: 4),
        const _SearchPill(),
        const SizedBox(height: 14),
        const _Categories(),
        const SizedBox(height: 12),
        ChipsRow(children: [
          PillChip(label: tr('مفتوح هسة'), icon: AppIcons.clock, active: false, onTap: () => context.push('/search?open=1')),
          for (final a in const [Amenity.wifi, Amenity.generator, Amenity.parking, Amenity.family, Amenity.shisha, Amenity.screen])
            PillChip(label: a.label, icon: a.icon, active: false, onTap: () => context.push('/search?amenity=${a.name}')),
        ]),
        const SizedBox(height: 14),
        const _AskCard(),
        const SizedBox(height: 20),
        if (app.placesLoading && places.isEmpty)
          const Padding(padding: EdgeInsets.all(60), child: Center(child: CupertinoActivityIndicator(radius: 14)))
        else if (app.placesError != null && places.isEmpty)
          ErrorRetry(message: app.placesError!, onRetry: app.loadPlaces)
        else ...[
          _NextTripCard(fallback: featured.isNotEmpty ? featured.first : (ranked.isEmpty ? null : ranked.first)),
          if (openNow.isNotEmpty) ...[
            const SizedBox(height: 30),
            SectionHeader(
              tr('مفتوح هسة'),
              subtitle: tr('حسب ساعات دوامهم'),
              action: tr('شوف الكل'),
              onAction: () => context.push('/search?open=1'),
            ),
            const SizedBox(height: 12),
            PlaceCarousel(places: openNow),
          ],
          if (app.offers.isNotEmpty) ...[
            const SizedBox(height: 30),
            const SectionHeader(tr('عروض اليوم'), subtitle: tr('خذ الكود وورّيه للكاشير')),
            const SizedBox(height: 12),
            SizedBox(
              height: 195,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                itemCount: app.offers.length,
                separatorBuilder: (_, __) => const SizedBox(width: 14),
                itemBuilder: (_, i) => OfferCard(offer: app.offers[i]),
              ),
            ),
          ],
          if (app.events.isNotEmpty) ...[
            const SizedBox(height: 30),
            const SectionHeader(tr('فعاليات هالأسبوع'), subtitle: tr('مباريات، موسيقى، وأكثر')),
            const SizedBox(height: 12),
            for (final e in app.events.take(4))
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.pad, 0, Gap.pad, 12),
                child: EventCard(event: e),
              ),
          ],
          const SizedBox(height: 18),
          const _VideosCard(),
          if (featured.isNotEmpty) ...[
            const SizedBox(height: 30),
            const SectionHeader(tr('الأفضل ببغداد'), subtitle: tr('اختيار الناس 2026')),
            const SizedBox(height: 12),
            PlaceCarousel(places: featured, cardWidth: 280, imageHeight: 200, badge: tr('الأفضل 2026')),
          ],
          const SizedBox(height: 22),
          const SectionHeader(tr('شنو مزاجك اليوم؟')),
          const SizedBox(height: 10),
          ChipsRow(children: [
            for (final m in Mood.values)
              PillChip(label: m.label, active: false, onTap: () => context.push('/search?mood=${m.name}')),
          ]),
          if (restaurants.isNotEmpty) ...[
            const SizedBox(height: 30),
            SectionHeader(
              tr('مطاعم لازم تجربها'),
              action: tr('شوف الكل'),
              onAction: () => context.push('/search?cat=restaurant'),
            ),
            const SizedBox(height: 12),
            PlaceCarousel(places: restaurants),
          ],
          const SizedBox(height: 26),
          const SectionHeader(tr('استكشف على الخريطة'), subtitle: tr('كل الأماكن قربك')),
          const SizedBox(height: 12),
          _MapTeaser(places: places),
          if (cafes.isNotEmpty) ...[
            const SizedBox(height: 30),
            SectionHeader(
              tr('كافيهات للقعدة والشغل'),
              action: tr('شوف الكل'),
              onAction: () => context.push('/search?cat=cafe'),
            ),
            const SizedBox(height: 12),
            PlaceCarousel(places: cafes),
          ],
          if (night.isNotEmpty) ...[
            const SizedBox(height: 30),
            SectionHeader(
              tr('سهرة الويكند'),
              action: tr('شوف الكل'),
              onAction: () => context.push('/search?mood=night'),
            ),
            const SizedBox(height: 12),
            PlaceCarousel(places: night),
          ],
          if (ranked.isNotEmpty) ...[
            const SizedBox(height: 26),
            SectionHeader(tr('الأعلى تقييماً'), action: tr('شوف الكل'), onAction: () => context.push('/search')),
            const SizedBox(height: 6),
            for (var i = 0; i < ranked.length && i < 5; i++) PlaceRow(place: ranked[i], rank: i + 1),
          ],
        ],
      ],
    );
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
                    Text(tr('فيديوهات من الأماكن'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.onLabel)),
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
        label: tr('اسأل وين نطلع'),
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
                    const Text(tr('اسأل وين نطلع'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(tr('«اريد كافيه هادي بيه واي فاي ومفتوح هسة»'), style: Txt.footnote, maxLines: 1, overflow: TextOverflow.ellipsis),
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

class _SearchPill extends StatelessWidget {
  const _SearchPill();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
      child: Tappable(
        label: tr('ابحث عن مطاعم وكافيهات وأماكن'),
        onTap: () => context.push('/search'),
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppColors.border),
            boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 3))],
          ),
          child: Row(
            children: [
              const Icon(AppIcons.search, size: 21),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr('مطاعم، كافيهات، مناطق…'),
                  style: TextStyle(fontSize: 16, color: AppColors.secondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories();

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, Color ink, Color fill, String label, VoidCallback onTap) => Expanded(
          child: Tappable(
            label: label,
            onTap: onTap,
            child: Container(
              height: 80,
              decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(18)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 26, color: ink),
                  const SizedBox(height: 6),
                  Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
      child: Row(
        children: [
          for (final c in PlaceCategory.values) ...[
            tile(c.icon, categoryColors(c).$2, categoryColors(c).$1, c.label, () => context.push('/search?cat=${c.name}')),
            const SizedBox(width: 8),
          ],
          tile(AppIcons.location_fill, AppColors.accentInk, AppColors.accentTint, tr('قريب مني'), () => context.go('/map')),
        ],
      ),
    );
  }
}

class _PointsPill extends StatelessWidget {
  const _PointsPill({required this.points});
  final int? points;

  @override
  Widget build(BuildContext context) {
    final p = points;
    return Tappable(
      label: p == null ? tr('اجمع نقاط') : trf('رصيدك {0} نقطة', [(formatCount(p))]),
      onTap: () => context.go('/account/wallet'),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: AppColors.accentTint, borderRadius: BorderRadius.circular(16)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.star_circle_fill, size: 17, color: AppColors.accentInk),
            const SizedBox(width: 5),
            Text(
              p == null ? tr('نقاطي') : formatCount(p),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.accentInk),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapTeaser extends StatelessWidget {
  const _MapTeaser({required this.places});
  final List<Place> places;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
      child: Tappable(
        label: tr('افتح الخريطة'),
        onTap: () => context.go('/map'),
        child: Stack(
          children: [
            MiniMap(places: places, height: 180),
            PositionedDirectional(
              start: 12,
              bottom: 12,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: AppColors.label, borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(AppIcons.map_fill, size: 16, color: AppColors.onLabel),
                    const SizedBox(width: 6),
                    Text(tr('افتح الخريطة'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.onLabel)),
                  ],
                ),
              ),
            ),
          ],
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
        final stops = next == null ? const <Place>[] : next.placeIds.map(app.placeById).whereType<Place>().toList();
        final cover = stops.isNotEmpty ? stops.first : widget.fallback;
        final all = cover?.photos ?? const <String>[];
        // With no trip, show another photo than the one in the carousel below.
        final photos = next == null && all.length > 1 ? all.sublist(1) : all;

        final kicker = next == null ? tr('طلعة جديدة') : trf('طلعتك الجاية · {0}', [(_when(next.date))]);
        final title = next == null ? tr('خطط طلعتك الجاية') : next.title;
        final sub = next == null ? tr('اختار أماكن بالترتيب وخلّي الخطة جاهزة') : stops.map((p) => p.name).join(tr('، '));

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
                    PlaceImage(url: photos.isEmpty ? null : photos.first, fallback: cover?.color ?? AppColors.accent),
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
                            decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              kicker,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.onAccent),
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
