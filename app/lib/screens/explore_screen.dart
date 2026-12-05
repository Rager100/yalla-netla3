import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../logic/logic.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _search = TextEditingController();
  Mood? _mood;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final query = _search.text;
    final searching = query.trim().isNotEmpty || _mood != null;
    final results = filterPlaces(app.places, query: query, mood: _mood);
    final featured = app.places.where((p) => p.featured).toList();

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: app.loadPlaces,
        child: ListView(
          padding: const EdgeInsets.only(top: 28, bottom: 120),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
              child: Row(
                children: [
                  const Expanded(child: Text('وين نطلع؟', style: Txt.xl)),
                  _PointsPill(points: app.profile?.points),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'مطاعم، كافيهات، أماكن ترفيه...',
                  prefixIcon: const Icon(Icons.search, color: Colors.white),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'امسح',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(_search.clear),
                        ),
                  fillColor: AppColors.surface1,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(27), borderSide: const BorderSide(color: AppColors.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(27), borderSide: const BorderSide(color: AppColors.border)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(27), borderSide: const BorderSide(color: AppColors.accentLine)),
                ),
              ),
            ),
            const SizedBox(height: 16),
            ChipsRow(children: [
              for (final m in Mood.values)
                PillChip(label: m.label, active: _mood == m, onTap: () => setState(() => _mood = _mood == m ? null : m)),
            ]),
            const SizedBox(height: 22),
            if (app.placesLoading && app.places.isEmpty)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (app.placesError != null && app.places.isEmpty)
              ErrorRetry(message: app.placesError!, onRetry: app.loadPlaces)
            else if (searching)
              _Results(results: results)
            else ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                child: ListRow(
                  leading: const _MiniMap(),
                  title: 'استكشف قربك',
                  extra: 'شوف الأماكن على الخريطة',
                  trailing: const Icon(Icons.chevron_left),
                  onTap: () => context.go('/map'),
                ),
              ),
              const SizedBox(height: 22),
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
                height: 360,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                  itemCount: featured.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (_, i) => _FeatureCard(place: featured[i]),
                ),
              ),
            ],
          ],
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
    return Material(
      color: AppColors.surface2,
      shape: const StadiumBorder(side: BorderSide(color: AppColors.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: () => context.go('/account'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add_circle_outline, size: 18, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(points == null ? 'اجمع نقاط' : '$points نقطة', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            ],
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
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.borderStrong),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.me,
          border: Border.all(color: Colors.white, width: 3),
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({required this.place});
  final Place place;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fav = app.favorites.contains(place.id);
    return SizedBox(
      width: 240,
      child: InkWell(
        onTap: () => context.push('/place/${place.id}'),
        borderRadius: BorderRadius.circular(Gap.radius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PlacePhoto(
              place: place,
              height: 290,
              children: [
                PositionedDirectional(
                  top: 12,
                  end: 12,
                  child: _FavButton(placeId: place.id, active: fav),
                ),
                PositionedDirectional(
                  bottom: 12,
                  start: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(10)),
                    child: const Text('الأفضل 2026', style: TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${place.name} — ${place.area}', style: Txt.strong, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(place.rating.toStringAsFixed(1), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(width: 6),
                RatingDots(value: place.rating),
                const SizedBox(width: 4),
                Text('(${formatCount(place.reviewCount)})', style: Txt.small),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FavButton extends StatelessWidget {
  const _FavButton({required this.placeId, required this.active});
  final String placeId;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: active ? 'شيل من المفضلة' : 'أضف للمفضلة',
        isSelected: active,
        icon: Icon(active ? Icons.favorite : Icons.favorite_border, color: active ? AppColors.heart : Colors.black),
        onPressed: () async {
          if (!await requireSignIn(context) || !context.mounted) return;
          try {
            await context.read<AppState>().toggleFavorite(placeId);
          } catch (e) {
            if (context.mounted) toastError(context, e);
          }
        },
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.results});
  final List<Place> results;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(results.isEmpty ? 'ماكو نتائج، جرّب كلمة ثانية' : '${results.length} نتيجة', style: Txt.h2),
          const SizedBox(height: 14),
          for (final p in results) ...[
            ListRow(
              leading: PlaceThumb(color: p.color),
              title: p.name,
              subtitle: '${p.typeLabel} · ${p.area} · ${p.price}',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(p.rating.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(width: 4),
                  const Icon(Icons.star, size: 16, color: AppColors.gold),
                ],
              ),
              onTap: () => context.push('/place/${p.id}'),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
