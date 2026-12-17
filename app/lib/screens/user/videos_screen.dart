import 'package:yalla_netla3/widgets/moderation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

/// Short videos people posted with their reviews, swiped up one after another.
class VideosScreen extends StatefulWidget {
  const VideosScreen({super.key});

  @override
  State<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends State<VideosScreen> with RefreshReviews<VideosScreen> {
 @override void reloadReviews(){setState((){_page=0;_future=repoOf(context).videoReviews();});}
  late Future<List<Review>> _future = repoOf(context).videoReviews();
  int _page = 0;

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            FutureBuilder<List<Review>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CupertinoActivityIndicator(color: Colors.white, radius: 14));
                }
                if (snap.hasError) {
                  return _Empty(
                    title: tr('ما گدرنا نجيب الفيديوهات'),
                    body: friendlyError(snap.error!),
                    action: tr('جرّب مرة ثانية'),
                    onAction: () => setState(() => _future = repoOf(context).videoReviews()),
                  );
                }
                final list = snap.data ?? const <Review>[];
                if (list.isEmpty) {
                  return _Empty(
                    title: tr('ماكو فيديوهات بعد'),
                    body: trf('ارفع فيديو قصير ويا تقييمك وخذ {0} نقطة زيادة.', [(plusPoints(Points.video))]),
                    action: tr('اكتب تقييم ويا فيديو'),
                    onAction: () async {
                      final pts = await showReviewSheet(context);
                      if (pts != null && context.mounted) {
                        toast(context, trf('شكراً! ربحت {0} نقطة', [pts]));
                        setState(() => _future = repoOf(context).videoReviews());
                      }
                    },
                  );
                }
                return PageView.builder(key:ObjectKey(_future),
                  scrollDirection: Axis.vertical,
                  itemCount: list.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => _VideoPage(key:ValueKey(list[i].id),review: list[i], active: i == _page),
                );
              },
            ),
            PositionedDirectional(
              top: MediaQuery.paddingOf(context).top + 8,
              end: 12,
              child: Tappable(
                label: tr('إغلاق'),
                onTap: _close,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
                  child: const Icon(AppIcons.xmark, color: Colors.white, size: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoPage extends StatefulWidget {
  const _VideoPage({super.key,required this.review, required this.active});
  final Review review;
  final bool active;

  @override
  State<_VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<_VideoPage> {
  VideoPlayerController? _c;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final path = widget.review.videoPath;
    if (path == null) return;
    final c = VideoPlayerController.networkUrl(Uri.parse(repoOf(context).mediaUrl(path)));
    _c = c;
    c.setLooping(true);
    c.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
      if (widget.active) c.play();
    }, onError: (_) {
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  void didUpdateWidget(covariant _VideoPage old) {
    super.didUpdateWidget(old);
    final c = _c;
    if (c == null || !c.value.isInitialized) return;
    if (widget.active && !c.value.isPlaying) c.play();
    if (!widget.active && c.value.isPlaying) c.pause();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final r = widget.review;
    final place = context.watch<AppState>().placeById(r.placeId);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (c == null || !c.value.isInitialized) return;
        c.value.isPlaying ? c.pause() : c.play();
        setState(() {});
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_failed)
            Center(child: Text(tr('ما گدرنا نشغّل هذا الفيديو'), style: TextStyle(color: Colors.white)))
          else if (c != null && c.value.isInitialized)
            Center(child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)))
          else
            const Center(child: CupertinoActivityIndicator(color: Colors.white)),
          if (c != null && c.value.isInitialized && !c.value.isPlaying)
            const Center(child: Icon(AppIcons.play_fill, color: Colors.white, size: 64)),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 260,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Color(0xCC000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            start: 16,
            end: 16,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(place?.name ?? '', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    SafetyMenu(r,color:Colors.white),Expanded(child:Text(r.authorName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white))),
                    const SizedBox(width: 8),
                    Stars(value: r.rating.toDouble(), size: 13),
                  ],
                ),
                const SizedBox(height: 6),
                Text(r.body, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, color: Colors.white)),
                if (place != null) ...[
                  const SizedBox(height: 12),
                  Tappable(
                    label: trf('روح لصفحة {0}', [(place.name)]),
                    onTap: () => context.push('/place/${place.id}'),
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(trf('شوف {0}', [(place.name)]), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          const SizedBox(width: 6),
                          const Icon(AppIcons.right_chevron, size: 14),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.body, required this.action, required this.onAction});
  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(AppIcons.videocam, size: 56, color: Colors.white),
            const SizedBox(height: 14),
            Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white)),
            const SizedBox(height: 6),
            Text(body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: Color(0xFFD1D1D6))),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black, minimumSize: const Size(0, 50)),
              onPressed: onAction,
              child: Text(action),
            ),
          ],
        ),
      ),
    );
  }
}
