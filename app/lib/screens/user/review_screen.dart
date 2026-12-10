import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  Future<List<Review>>? _mine;
  bool? _wasSignedIn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = context.watch<AppState>().signedIn;
    if (_wasSignedIn != signedIn) {
      _wasSignedIn = signedIn;
      _mine = signedIn ? repoOf(context).myReviews() : Future.value(const <Review>[]);
    }
  }

  Future<void> _write() async {
    final pts = await showReviewSheet(context);
    if (pts == null || !mounted) return;
    setState(() => _mine = repoOf(context).myReviews());
    toast(context, 'شكراً! ربحت $pts نقطة');
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return LargeTitlePage(
      title: 'قيّم',
      background: AppColors.grouped,
      onRefresh: app.signedIn
          ? () async {
              final f = repoOf(context).myReviews();
              setState(() => _mine = f);
              await f;
            }
          : null,
      children: [
        const SizedBox(height: 8),
        _Hero(onWrite: _write),
        const SizedBox(height: 16),
        FutureBuilder<List<Review>>(
          future: _mine,
          builder: (context, snap) {
            final mine = snap.data ?? const <Review>[];
            final progress = monthlyProgress(mine, DateTime.now()).clamp(0, monthlyGoal);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Challenge(progress: progress),
                const SizedBox(height: 8),
                CupertinoListSection.insetGrouped(
                  backgroundColor: AppColors.grouped,
                  header: const Text('إنجازاتك'),
                  children: [
                    for (final a in achievements(mine))
                      CupertinoListTile(
                        leading: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: a.done ? AppColors.accent : AppColors.fill,
                          ),
                          child: Icon(
                            a.done ? CupertinoIcons.checkmark_alt : CupertinoIcons.lock_fill,
                            size: 15,
                            color: a.done ? Colors.black : AppColors.secondary,
                          ),
                        ),
                        title: Text(a.title),
                        subtitle: Text(a.sub),
                        trailing: Text(
                          plusPoints(a.points),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.accentInk),
                        ),
                      ),
                  ],
                ),
                if (mine.isNotEmpty)
                  CupertinoListSection.insetGrouped(
                    backgroundColor: AppColors.grouped,
                    header: const Text('تقييماتي'),
                    children: [
                      for (final r in mine.take(10))
                        Builder(builder: (context) {
                          final place = app.placeById(r.placeId);
                          return CupertinoListTile(
                            title: Text(place?.name ?? 'مكان'),
                            subtitle: Text(relativeDay(r.createdAt, DateTime.now())),
                            additionalInfo: Semantics(
                              label: '${r.rating} من 5',
                              excludeSemantics: true,
                              child: Stars(value: r.rating.toDouble(), size: 12),
                            ),
                            trailing: const CupertinoListTileChevron(),
                            onTap: place == null ? null : () => context.push('/place/${place.id}'),
                          );
                        }),
                    ],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onWrite});
  final VoidCallback onWrite;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Gap.pad),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(color: AppColors.accentTint, shape: BoxShape.circle),
                child: const Icon(CupertinoIcons.star_fill, color: AppColors.accentInk, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('شاركنا تجربتك', style: Txt.title3),
                    Text('رأيك يساعد غيرك يختار وين يطلع', style: Txt.footnote),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Row(
            children: [
              Expanded(child: _PointsChip('تقييم', Points.review)),
              SizedBox(width: 8),
              Expanded(child: _PointsChip('صورة', Points.photo)),
              SizedBox(width: 8),
              Expanded(child: _PointsChip('فيديو', Points.video)),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onWrite,
            icon: const Icon(CupertinoIcons.square_pencil, size: 19),
            label: const Text('اكتب تقييم'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onWrite,
            icon: const Icon(CupertinoIcons.camera, size: 19),
            label: const Text('ارفع صورة أو فيديو'),
          ),
        ],
      ),
    );
  }
}

class _PointsChip extends StatelessWidget {
  const _PointsChip(this.label, this.points);
  final String label;
  final int points;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: AppColors.grouped, borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          Text(plusPoints(points), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.accentInk)),
          Text(label, style: Txt.footnote),
        ],
      ),
    );
  }
}

class _Challenge extends StatelessWidget {
  const _Challenge({required this.progress});
  final int progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Gap.pad),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const TileIcon(CupertinoIcons.gift_fill, Color(0xFFAF52DE)),
              const SizedBox(width: 10),
              const Expanded(child: Text('تحدي الشهر', style: Txt.headline)),
              Text('$progress من $monthlyGoal', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 10),
          const Text('قيّم $monthlyGoal أماكن هالشهر واربح خصم 15% بأماكن مختارة.', style: Txt.secondary),
          const SizedBox(height: 12),
          Semantics(
            label: 'التقدم $progress من $monthlyGoal',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress / monthlyGoal,
                minHeight: 8,
                backgroundColor: AppColors.fillStrong,
                color: AppColors.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
