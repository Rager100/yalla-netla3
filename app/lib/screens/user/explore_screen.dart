import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _search = TextEditingController();
  Mood? _mood;
  PlaceCategory? _category;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'صباح الخير';
    if (h < 17) return 'هلا بيك';
    return 'مساء الخير';
  }

  void _clearFilters() => setState(() {
        _search.clear();
        _mood = null;
        _category = null;
      });

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final query = _search.text;
    final filtering = query.trim().isNotEmpty || _mood != null || _category != null;
    final results = filterPlaces(app.places, query: query, mood: _mood, category: _category);
    final featured = app.places.where((p) => p.featured).toList();
    final topRated = (app.places.where((p) => !p.featured).toList()..sort((a, b) => b.rating.compareTo(a.rating))).take(4).toList();
    final name = app.profile?.displayName;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: app.loadPlaces,
        child: ListView(
          padding: const EdgeInsets.only(top: 24, bottom: 120),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name == null ? _greeting() : '${_greeting()}، $name', style: Txt.small),
                        const SizedBox(height: 2),
                        const Text('وين نطلع اليوم؟', style: Txt.xl),
                      ],
                    ),
                  ),
                  _PointsPill(points: app.profile?.points),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'مطاعم، كافيهات، أماكن ترفيه...',
                  prefixIcon: const Icon(Icons.search, color: AppColors.textSoft),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(tooltip: 'امسح البحث', icon: const Icon(Icons.close), onPressed: () => setState(_search.clear)),
                  fillColor: AppColors.surface1,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: const BorderSide(color: AppColors.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: const BorderSide(color: AppColors.border)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(28), borderSide: const BorderSide(color: AppColors.accentLine, width: 1.5)),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: Gap.pad),
              child: _NextTripCard(),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
              child: Row(
                children: [
                  for (final c in PlaceCategory.values) ...[
                    if (c != PlaceCategory.values.first) const SizedBox(width: 10),
                    Expanded(
                      child: _CategoryTile(
                        category: c,
                        count: app.places.where((p) => p.category == c).length,
                        active: _category == c,
                        onTap: () => setState(() => _category = _category == c ? null : c),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            ChipsRow(children: [
              for (final m in Mood.values)
                PillChip(label: m.label, active: _mood == m, onTap: () => setState(() => _mood = _mood == m ? null : m)),
            ]),
            const SizedBox(height: 24),
            if (app.placesLoading && app.places.isEmpty)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (app.placesError != null && app.places.isEmpty)
              ErrorRetry(message: app.placesError!, onRetry: app.loadPlaces)
            else if (filtering)
              _Results(results: results, onClear: _clearFilters)
            else ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: Gap.pad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('اختيار الناس 2026', style: Txt.small),
                    Text('أماكن لازم تجربها', style: Txt.h2),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 330,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                  itemCount: featured.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (_, i) => _FeatureCard(place: featured[i]),
                ),
              ),
              const SizedBox(height: 28),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                child: SectionTitle(
                  'الأعلى تقييماً',
                  action: TextButton(onPressed: () => context.go('/map'), child: const Text('شوف الكل')),
                ),
              ),
              const SizedBox(height: 6),
              for (var i = 0; i < topRated.length; i++)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Gap.pad, 0, Gap.pad, 12),
                  child: _RankRow(rank: i + 1, place: topRated[i]),
                ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                child: ListRow(
                  leading: const _MiniMap(),
                  title: 'استكشف قربك',
                  extra: 'شوف كل الأماكن على الخريطة',
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.go('/map'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.category, required this.count, required this.active, required this.onTap});

  final PlaceCategory category;
  final int count;
  final bool active;
  final VoidCallback onTap;

  (Color, Color) get _colors => switch (category) {
        PlaceCategory.restaurant => (AppColors.catFood, AppColors.catFoodInk),
        PlaceCategory.cafe => (AppColors.catCafe, AppColors.catCafeInk),
        PlaceCategory.entertainment => (AppColors.catFun, AppColors.catFunInk),
      };

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = _colors;
    return Semantics(
      button: true,
      selected: active,
      label: '${category.label}، ${countLabel(count)}',
      excludeSemantics: true,
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Gap.radius),
          side: BorderSide(color: active ? ink : Colors.transparent, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Gap.radius),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 96),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(12)),
                  child: Icon(category.icon, color: ink, size: 22),
                ),
                const SizedBox(height: 10),
                Text(category.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text(countLabel(count), style: Txt.xs),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PointsPill extends StatelessWidget {
  const _PointsPill({required this.points});
  final int? points;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: points == null ? 'اجمع نقاط' : 'رصيدك $points نقطة',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface2,
        shape: const StadiumBorder(side: BorderSide(color: AppColors.border)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => context.go('/account'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.toll_outlined, size: 18, color: AppColors.accent),
                  const SizedBox(width: 6),
                  Text(points == null ? 'نقاطي' : '$points', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniMap extends StatelessWidget {
  const _MiniMap();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: const Color(0xFF232838),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderStrong),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.me, border: Border.all(color: Colors.white, width: 3)),
      ),
    );
  }
}

/// Featured card: details sit on the photo over a dark scrim so they stay readable.
class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.place});
  final Place place;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fav = app.favorites.contains(place.id);
    return SizedBox(
      width: 260,
      child: Semantics(
        button: true,
        label: '${place.name}، ${place.typeLabel}، ${place.area}، التقييم ${place.rating.toStringAsFixed(1)}',
        child: InkWell(
          onTap: () => context.push('/place/${place.id}'),
          borderRadius: BorderRadius.circular(20),
          child: PlacePhoto(
            place: place,
            radius: 20,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    stops: [0, 0.45, 0.7],
                    colors: [Color(0xD9000000), Color(0x59000000), Colors.transparent],
                  ),
                ),
              ),
              PositionedDirectional(
                top: 14,
                start: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.ember, borderRadius: BorderRadius.circular(10)),
                  child: const Text('الأفضل 2026', style: TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ),
              PositionedDirectional(top: 8, end: 8, child: _FavButton(place: place, active: fav)),
              PositionedDirectional(
                start: 14,
                end: 14,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(place.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text('${place.typeLabel} · ${place.area} · ${place.price}', style: Txt.smallSoft.copyWith(fontSize: 13)),
                    const SizedBox(height: 4),
                    RatingLabel(value: place.rating, count: formatCount(place.reviewCount)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FavButton extends StatelessWidget {
  const _FavButton({required this.place, required this.active});
  final Place place;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: active ? 'شيل ${place.name} من المفضلة' : 'أضف ${place.name} للمفضلة',
        isSelected: active,
        icon: Icon(active ? Icons.favorite : Icons.favorite_border, color: active ? AppColors.heartOnLight : Colors.black),
        onPressed: () async {
          if (!await requireSignIn(context) || !context.mounted) return;
          try {
            await context.read<AppState>().toggleFavorite(place.id);
          } catch (e) {
            if (context.mounted) toastError(context, e);
          }
        },
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.rank, required this.place});
  final int rank;
  final Place place;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push('/place/${place.id}'),
      borderRadius: BorderRadius.circular(14),
      child: Row(
        children: [
          ExcludeSemantics(
            child: SizedBox(
              width: 24,
              child: Text('$rank', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
            ),
          ),
          const SizedBox(width: 10),
          Container(width: 72, height: 72, decoration: BoxDecoration(color: place.color, borderRadius: BorderRadius.circular(14))),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(place.name, style: Txt.strong),
                Text('${place.typeLabel} · ${place.area} · ${place.price}', style: Txt.small),
                const SizedBox(height: 2),
                RatingLabel(value: place.rating),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.results, required this.onClear});
  final List<Place> results;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: SectionTitle(
              results.isEmpty ? 'ماكو نتائج' : '${results.length} نتيجة',
              action: TextButton.icon(onPressed: onClear, icon: const Icon(Icons.close, size: 18), label: const Text('امسح الفلاتر')),
            ),
          ),
          if (results.isEmpty) const EmptyNote('جرّب كلمة ثانية أو شيل أحد الفلاتر.'),
          const SizedBox(height: 8),
          for (final p in results) ...[
            ListRow(
              leading: PlaceThumb(color: p.color),
              title: p.name,
              subtitle: '${p.typeLabel} · ${p.area} · ${p.price}',
              trailing: RatingLabel(value: p.rating),
              onTap: () => context.push('/place/${p.id}'),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

/// Hadid-style hero: accent card with dark ink showing the next planned trip.
class _NextTripCard extends StatefulWidget {
  const _NextTripCard();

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
      _trips = signedIn ? repoOf(context).trips() : Future.value(const <Trip>[]);
    }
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
        final kicker = next == null ? 'ما عندك طلعة جاية' : 'طلعتك الجاية · ${formatDate(next.date)}';
        final title = next == null ? 'خطط طلعتك الجاية' : next.title;
        final sub = next == null
            ? 'اختار أماكن بالترتيب وخلّي الخطة جاهزة'
            : next.placeIds.map(app.placeById).whereType<Place>().map((p) => p.name).join(' ← ');
        return Semantics(
          button: true,
          label: '$kicker، $title',
          excludeSemantics: true,
          child: Material(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => context.go('/trips'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(kicker, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.bg)),
                          Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.25, color: AppColors.bg)),
                          Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: AppColors.bg)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(color: AppColors.bg, shape: BoxShape.circle),
                      child: const Icon(Icons.chevron_left, color: AppColors.accent),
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
