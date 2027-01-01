import 'package:yalla_netla3/widgets/moderation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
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
import 'package:yalla_netla3/widgets/glass_surface.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _Social {
  const _Social(this.board, this.friends, this.feed);
  final List<LeaderRow> board;
  final List<Friend> friends;
  final List<Review> feed;
}

class _ReviewScreenState extends State<ReviewScreen> with RefreshReviews<ReviewScreen> {
 @override void reloadReviews(){if(_wasSignedIn==true)setState(()=>_social=_loadSocial());}
  Future<List<Review>>? _mine;
  Future<_Social>? _social;
  bool? _wasSignedIn;

  Future<_Social> _loadSocial() async {
    final repo = repoOf(context);
    final r = await Future.wait([repo.leaderboard(), repo.following()]);
    final friends = r[1] as List<Friend>;
    final feed = await repo.friendsFeed(friends.map((f) => f.id).toList());
    return _Social(r[0] as List<LeaderRow>, friends, feed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = context.watch<AppState>().signedIn;
    if (_wasSignedIn != signedIn) {
      _wasSignedIn = signedIn;
      _mine = signedIn ? repoOf(context).myReviews() : Future.value(const <Review>[]);
      _social = signedIn ? _loadSocial() : null;
    }
  }

  Future<void> _write() async {
    final pts = await showReviewSheet(context);
    if (pts == null || !mounted) return;
    setState(() => _mine = repoOf(context).myReviews());
    toast(context, reviewThanks(pts));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return InlinePage(
      title: tr('قيّم'),
      onRefresh: app.signedIn
          ? () async {
              final f = repoOf(context).myReviews();
              final g = _loadSocial();
              setState(() {
                _mine = f;
                _social = g;
              });
              await Future.wait([f, g]);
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
                if (app.signedIn)
                  FutureBuilder<_Social>(
                    future: _social,
                    builder: (context, snap) {
                      final soc = snap.data;
                      if (soc == null) return const SizedBox(height: 8);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 16),
                          _Board(rows: soc.board, me: repoOf(context).currentUser?.id),
                          const SizedBox(height: 16),
                          _Feed(
                            friends: soc.friends,
                            feed: soc.feed,
                            onAdded: () => setState(() => _social = _loadSocial()),
                          ),
                        ],
                      );
                    },
                  ),
                const SizedBox(height: 8),
                CupertinoListSection.insetGrouped(
                  backgroundColor: Colors.transparent,
                  separatorColor: AppColors.separator,
                  decoration: glassBox(),
                  header: Text(tr('إنجازاتك'), style: Txt.title3),
                  children: [
                    for (final a in achievements(mine))
                      CupertinoListTile(
                        leading: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: a.done ? AppColors.accent : AppColors.glassTile,
                          ),
                          child: Icon(
                            a.done ? AppIcons.checkmark_alt : AppIcons.lock_fill,
                            size: 15,
                            color: a.done ? AppColors.onAccent : AppColors.secondary,
                          ),
                        ),
                        title: Text(a.title),
                        subtitle: Text(a.sub),
                        trailing: Text(
                          plusPoints(a.points),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.accentInk),
                        ),
                      ),
                  ],
                ),
                if (mine.isNotEmpty)
                  CupertinoListSection.insetGrouped(
                    backgroundColor: Colors.transparent,
                    separatorColor: AppColors.separator,
                    decoration: glassBox(),
                    header: Text(tr('تقييماتي'), style: Txt.title3),
                    children: [
                      for (final r in mine.take(10))
                        Builder(builder: (context) {
                          final place = app.placeById(r.placeId);
                          return CupertinoListTile(
                            title: Text(place?.name ?? tr('مكان')),
                            subtitle: Text(relativeDay(r.createdAt, DateTime.now())),
                            additionalInfo: Semantics(
                              label: trf('{0} من 5', [(r.rating)]),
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
      decoration: glassBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: AppColors.accentTint, shape: BoxShape.circle),
                child: Icon(AppIcons.star_fill, color: AppColors.accentInk, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('شاركنا تجربتك'), style: Txt.title3),
                    Text(tr('رأيك يساعد غيرك يختار وين يطلع'), style: Txt.footnote),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _PointsChip(tr('تقييم'), Points.review)),
              SizedBox(width: 8),
              Expanded(child: _PointsChip(tr('صورة'), Points.photo)),
              SizedBox(width: 8),
              Expanded(child: _PointsChip(tr('فيديو'), Points.video)),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onWrite,
            icon: const Icon(AppIcons.square_pencil, size: 19),
            label: Text(tr('اكتب تقييم')),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onWrite,
            icon: const Icon(AppIcons.camera, size: 19),
            label: Text(tr('ارفع صورة أو فيديو')),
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
      decoration: glassBox(radius: 14, color: AppColors.glassTile, lifted: false),
      child: Column(
        children: [
          Text(plusPoints(points), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.accentInk)),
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
      decoration: glassBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const TileIcon(AppIcons.gift_fill, Color(0xFFAF52DE)),
              const SizedBox(width: 10),
              Expanded(child: Text(tr('تحدي الشهر'), style: Txt.headline)),
              Text(trf('{0} من {1}', [progress, monthlyGoal]), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 10),
          Text(trf('قيّم {0} أماكن هالشهر واربح خصم 15% بأماكن مختارة.', [monthlyGoal]), style: Txt.secondary),
          const SizedBox(height: 12),
          Semantics(
            label: trf('التقدم {0} من {1}', [progress, monthlyGoal]),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress / monthlyGoal,
                minHeight: 8,
                backgroundColor: AppColors.isDark ? const Color(0x33ffffff) : AppColors.fillStrong,
                color: AppColors.accentInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _Board extends StatelessWidget {
  const _Board({required this.rows, required this.me});
  final List<LeaderRow> rows;
  final String? me;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Gap.pad),
      padding: const EdgeInsets.all(16),
      decoration: glassBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TileIcon(AppIcons.chart_bar_alt_fill, Color(0xFFFF9500)),
              SizedBox(width: 10),
              Expanded(child: Text(tr('أكثر المقيّمين ببغداد هالشهر'), style: Txt.headline)),
            ],
          ),
          const SizedBox(height: 10),
          if (rows.isEmpty)
            Text(tr('لسه ماكو نقاط هالشهر. اكتب تقييم وكون الأول!'), style: Txt.secondary)
          else
            for (final r in rows)
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: BoxDecoration(
                  color: r.userId == me ? AppColors.accentTint : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    SizedBox(width: 26, child: Text('${r.rank}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                    Expanded(
                      child: Text(r.userId == me ? tr('إنت') : r.name,
                          style: TextStyle(fontSize: 15, fontWeight: r.userId == me ? FontWeight.w700 : FontWeight.w400)),
                    ),
                    Text(trf('{0} نقطة', [(formatCount(r.points))]),
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: r.userId == me ? AppColors.accentInk : AppColors.label)),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _Feed extends StatelessWidget {
  const _Feed({required this.friends, required this.feed, required this.onAdded});
  final List<Friend> friends;
  final List<Review> feed;
  final VoidCallback onAdded;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Gap.pad),
      padding: const EdgeInsets.all(16),
      decoration: glassBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const TileIcon(AppIcons.person_2_fill, Color(0xFF0A84FF)),
              const SizedBox(width: 10),
              Expanded(child: Text(tr('شنو صاير بالربع'), style: Txt.headline)),
              Tappable(
                label: tr('ضيف صديق'),
                onTap: () async {
                  final ok = await showAddFriendSheet(context);
                  if (ok == true) onAdded();
                },
                child: const SizedBox(width: 44, height: 44, child: Icon(AppIcons.person_add, size: 22)),
              ),
            ],
          ),
          if (friends.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(tr('ضيف ربعك بكودهم وشوف وين يطلعون وشنو يقيّمون.'), style: Txt.secondary),
            )
          else if (feed.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(tr('ربعك ما قيّموا شي بعد.'), style: Txt.secondary),
            )
          else
            for (final r in feed.take(8))
              Builder(builder: (context) {
                final place = app.placeById(r.placeId);
                return Tappable(
                  label: trf('{0} قيّم {1}', [(r.authorName), (place?.name ?? '')]),
                  onTap: place == null ? null : () => context.push('/place/${place.id}'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SafetyMenu(r),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text.rich(
                                TextSpan(children: [
                                  TextSpan(text: r.authorName, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  TextSpan(text: tr(' قيّم ')),
                                  TextSpan(text: place?.name ?? tr('مكان'), style: const TextStyle(fontWeight: FontWeight.w700)),
                                ]),
                                style: const TextStyle(fontSize: 15),
                              ),
                              const SizedBox(height: 2),
                              Stars(value: r.rating.toDouble(), size: 12),
                              const SizedBox(height: 2),
                              Text(r.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.subhead),
                              Text(relativeDay(r.createdAt, DateTime.now()), style: Txt.caption),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
        ],
      ),
    );
  }
}
