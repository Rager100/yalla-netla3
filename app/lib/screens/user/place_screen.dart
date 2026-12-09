import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';

class PlaceScreen extends StatefulWidget {
  const PlaceScreen({super.key, required this.placeId});
  final String placeId;

  @override
  State<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends State<PlaceScreen> {
  late Future<List<Review>> _reviews;
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    _reviews = _loadReviews();
  }

  Future<List<Review>> _loadReviews() => repoOf(context).reviewsFor(widget.placeId, limit: 50);

  Future<void> _open(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) toast(context, 'ما گدرنا نفتح الرابط');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final place = app.placeById(widget.placeId);

    if (place == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: app.placesLoading
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('هذا المكان مو موجود.'),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: () => context.go('/'), child: const Text('ارجع للرئيسية')),
                  ],
                ),
        ),
      );
    }

    final fav = app.favorites.contains(place.id);
    final mapsQuery = place.lat != null ? '${place.lat},${place.lng}' : Uri.encodeComponent('${place.name} ${place.area} بغداد');

    return Scaffold(
      body: Column(
        children: [
          SizedBox(
            height: 230 + MediaQuery.of(context).padding.top,
            child: PlacePhoto(
              place: place,
              radius: 0,
              iconSize: 48,
              children: [
                PositionedDirectional(
                  top: MediaQuery.of(context).padding.top + 12,
                  start: 16,
                  child: _RoundButton(
                    icon: Icons.arrow_forward,
                    tooltip: 'رجوع',
                    onTap: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/');
                      }
                    },
                  ),
                ),
                PositionedDirectional(
                  top: MediaQuery.of(context).padding.top + 12,
                  end: 16,
                  child: _RoundButton(
                    icon: fav ? Icons.favorite : Icons.favorite_border,
                    color: AppColors.heart,
                    tooltip: fav ? 'شيل من المفضلة' : 'أضف للمفضلة',
                    onTap: () async {
                      if (!await requireSignIn(context) || !context.mounted) return;
                      try {
                        final now = await context.read<AppState>().toggleFavorite(place.id);
                        if (context.mounted) toast(context, now ? 'انحفظ بالمفضلة' : 'انشال من المفضلة');
                      } catch (e) {
                        if (context.mounted) toastError(context, e);
                      }
                    },
                  ),
                ),
                PositionedDirectional(
                  bottom: 12,
                  end: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
                    child: Text('1 / ${place.photoCount} صورة', style: const TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                final f = _loadReviews();
                setState(() => _reviews = f);
                await f;
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Gap.pad, 18, Gap.pad, 24),
                children: [
                  Text(place.name, style: Txt.title),
                  const SizedBox(height: 4),
                  Text(
                    [place.typeLabel, place.area, place.price, if (place.openUntil != null) 'مفتوح حتى ${place.openUntil}'].join(' · '),
                    style: Txt.small,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.star, size: 16, color: AppColors.gold),
                      const SizedBox(width: 4),
                      Text(place.rating.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(' · ${formatCount(place.reviewCount)} تقييم', style: Txt.small),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final t in place.tags)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(color: AppColors.accentDeep, borderRadius: BorderRadius.circular(8)),
                          child: Text(t, style: const TextStyle(fontSize: 12, color: AppColors.accent, fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _Action(icon: Icons.call_outlined, label: 'اتصال', onTap: place.phone == null ? null : () => _open('tel:${place.phone}')),
                      _Action(icon: Icons.chat_outlined, label: 'واتساب', onTap: place.whatsapp == null ? null : () => _open('https://wa.me/${place.whatsapp}')),
                      _Action(icon: Icons.place_outlined, label: 'الموقع', onTap: () => _open('https://www.google.com/maps/search/?api=1&query=$mapsQuery')),
                      _Action(icon: Icons.menu_book_outlined, label: 'المنيو', onTap: () => toast(context, 'المنيو راح يتوفر قريباً')),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FutureBuilder<List<Review>>(
                    future: _reviews,
                    builder: (context, snap) {
                      final list = snap.data ?? const <Review>[];
                      final shown = _showAll ? list : list.take(3).toList();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SectionTitle(
                            'آراء الزباين',
                            action: list.length > 3
                                ? TextButton(
                                    onPressed: () => setState(() => _showAll = !_showAll),
                                    child: Text(_showAll ? 'أقل' : 'كل التقييمات'),
                                  )
                                : null,
                          ),
                          const SizedBox(height: 8),
                          if (snap.connectionState == ConnectionState.waiting)
                            const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
                          else if (snap.hasError)
                            ErrorRetry(message: friendlyError(snap.error!), onRetry: () => setState(() => _reviews = _loadReviews()))
                          else if (list.isEmpty)
                            const EmptyNote('ماكو تقييمات بالتطبيق بعد. كون أول واحد!')
                          else
                            for (final r in shown) _ReviewCard(review: r),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(Gap.pad, 12, Gap.pad, 16 + MediaQuery.of(context).padding.bottom),
            decoration: const BoxDecoration(
              color: AppColors.surface2,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () async {
                      final ok = await showBookingSheet(context, place);
                      if (ok == true && context.mounted) toast(context, 'انرسل طلب الحجز ✓ تابعه من حجوزاتي');
                    },
                    child: const Text('احجز طاولة'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () async {
                    final pts = await showReviewSheet(context, placeId: place.id);
                    if (pts != null && context.mounted) {
                      setState(() => _reviews = _loadReviews());
                      toast(context, 'شكراً! ربحت $pts نقطة 🎉');
                    }
                  },
                  child: const Text('اكتب تقييم'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.tooltip, required this.onTap, this.color = Colors.white});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface2,
      shape: const CircleBorder(),
      child: IconButton(tooltip: tooltip, icon: Icon(icon, color: color), onPressed: onTap),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: AppColors.surface2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Gap.radius), side: const BorderSide(color: AppColors.border)),
          child: InkWell(
            borderRadius: BorderRadius.circular(Gap.radius),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                children: [
                  Icon(icon, size: 20, color: onTap == null ? AppColors.textMuted : AppColors.accent),
                  const SizedBox(height: 4),
                  Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final Review review;

  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(Gap.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(name: review.authorName),
              const SizedBox(width: 8),
              Text(review.authorName, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(width: 6),
              Text('★' * review.rating, style: const TextStyle(color: AppColors.gold, fontSize: 12)),
              const Spacer(),
              Text(relativeDay(review.createdAt, DateTime.now()), style: Txt.xs),
            ],
          ),
          const SizedBox(height: 6),
          Text(review.body, style: Txt.body),
          if (review.photoPath != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                repo.mediaUrl(review.photoPath!),
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox(),
              ),
            ),
          ],
          if (review.videoPath != null)
            TextButton.icon(
              onPressed: () => launchUrl(Uri.parse(repo.mediaUrl(review.videoPath!)), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.play_circle_outline),
              label: const Text('شوف الفيديو'),
            ),
        ],
      ),
    );
  }
}
