import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_map.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

const _galleryHeight = 320.0;

class PlaceScreen extends StatefulWidget {
  const PlaceScreen({super.key, required this.placeId});
  final String placeId;

  @override
  State<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends State<PlaceScreen> {
  final _scroll = ScrollController();
  late Future<List<Review>> _reviews;
  bool _showAll = false;
  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    _reviews = _loadReviews();
    _scroll.addListener(() {
      final c = _scroll.hasClients && _scroll.offset > _galleryHeight - kToolbarHeight - 30;
      if (c != _collapsed) setState(() => _collapsed = c);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<List<Review>> _loadReviews() => repoOf(context).reviewsFor(widget.placeId, limit: 50);

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  Future<void> _open(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) toast(context, 'ما گدرنا نفتح الرابط');
  }

  Future<void> _writeReview(Place place) async {
    final pts = await showReviewSheet(context, placeId: place.id);
    if (pts != null && mounted) {
      setState(() => _reviews = _loadReviews());
      toast(context, 'شكراً! ربحت $pts نقطة');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final place = app.placeById(widget.placeId);

    if (place == null) {
      return Scaffold(
        appBar: AppBar(leading: CupertinoNavigationBarBackButton(onPressed: _back)),
        body: Center(
          child: app.placesLoading
              ? const CupertinoActivityIndicator(radius: 14)
              : Padding(
                  padding: const EdgeInsets.all(Gap.pad),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(CupertinoIcons.map_pin_ellipse, size: 40, color: AppColors.secondary),
                      const SizedBox(height: 12),
                      const Text('هذا المكان مو موجود.', style: Txt.headline),
                      const SizedBox(height: 16),
                      OutlinedButton(onPressed: () => context.go('/'), child: const Text('ارجع للرئيسية')),
                    ],
                  ),
                ),
        ),
      );
    }

    final (rank, total) = categoryRank(app.places, place);
    final plural = place.category == PlaceCategory.entertainment ? 'أماكن ترفيه' : place.category.label;
    final phone = place.phone;
    final whatsapp = place.whatsapp;
    final open = place.openUntil;

    return Scaffold(
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverAppBar(
            pinned: true,
            stretch: true,
            expandedHeight: _galleryHeight,
            backgroundColor: AppColors.bg,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            systemOverlayStyle: _collapsed ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
            automaticallyImplyLeading: false,
            leading: Center(child: RoundIconButton(icon: CupertinoIcons.left_chevron, label: 'رجوع', onTap: _back, size: 34)),
            leadingWidth: 64,
            title: AnimatedOpacity(
              opacity: _collapsed ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            actions: [HeartButton(place: place), const SizedBox(width: 8)],
            shape: _collapsed ? const Border(bottom: BorderSide(color: AppColors.separator, width: 0.5)) : null,
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: _Gallery(place: place),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.pad, 18, Gap.pad, 0),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Text(place.name, style: Txt.title1),
                const SizedBox(height: 6),
                RatingRow(value: place.rating, count: place.reviewCount, size: 15),
                if (total > 1) ...[
                  const SizedBox(height: 4),
                  Text('#$rank من $total $plural ببغداد', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 4),
                Text('${place.typeLabel} · ${place.price} · ${place.area}', style: Txt.secondary),
                if (open != null && open.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(CupertinoIcons.clock, size: 16, color: AppColors.accentInk),
                      const SizedBox(width: 6),
                      Text(
                        'مفتوح لحد $open',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.accentInk),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _Action(
                      icon: CupertinoIcons.phone_fill,
                      label: 'اتصال',
                      onTap: phone == null || phone.isEmpty ? null : () => _open(Uri(scheme: 'tel', path: phone)),
                    ),
                    _Action(
                      icon: CupertinoIcons.chat_bubble_text_fill,
                      label: 'واتساب',
                      onTap: whatsapp == null || whatsapp.isEmpty
                          ? null
                          : () => _open(Uri.parse(
                                'https://wa.me/$whatsapp?text=${Uri.encodeComponent('مرحبا، شفت ${place.name} على تطبيق يلا نطلع وأريد أستفسر')}',
                              )),
                    ),
                    _Action(icon: directionsIcon, label: 'الاتجاهات', onTap: () => openDirections(context, place)),
                    _Action(
                      icon: CupertinoIcons.doc_text_fill,
                      label: 'المنيو',
                      onTap: () => toast(context, 'المنيو راح يتوفر قريباً'),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const Divider(height: 0.5),
                if (place.tags.isNotEmpty || place.moods.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text('عن المكان', style: Txt.title3),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in place.tags) _Tag(t),
                      for (final m in place.moods) _Tag('يناسب ${m.audience}', icon: CupertinoIcons.person_2_fill),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Divider(height: 0.5),
                ],
                const SizedBox(height: 20),
                const Text('الموقع', style: Txt.title3),
                const SizedBox(height: 10),
                Tappable(
                  label: 'افتح ${place.name} بالخرائط',
                  onTap: () => openDirections(context, place),
                  child: MiniMap(places: [place], focus: place, height: 170, zoom: 15),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(CupertinoIcons.location_fill, size: 16, color: AppColors.secondary),
                    const SizedBox(width: 6),
                    Expanded(child: Text('${place.area}، بغداد', style: Txt.secondary)),
                    Tappable(
                      label: 'الاتجاهات',
                      onTap: () => openDirections(context, place),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          'الاتجاهات',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 0.5),
                const SizedBox(height: 20),
                _ReviewsSummary(place: place),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _writeReview(place),
                  icon: const Icon(CupertinoIcons.square_pencil, size: 19),
                  label: const Text('اكتب تقييم'),
                ),
                const SizedBox(height: 10),
                FutureBuilder<List<Review>>(
                  future: _reviews,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator());
                    }
                    if (snap.hasError) {
                      return ErrorRetry(
                        message: friendlyError(snap.error!),
                        onRetry: () => setState(() => _reviews = _loadReviews()),
                      );
                    }
                    final list = snap.data ?? const <Review>[];
                    if (list.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text('ماكو تقييمات بالتطبيق بعد. كون أول واحد!', style: Txt.secondary),
                      );
                    }
                    final shown = _showAll ? list : list.take(3).toList();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final r in shown) _ReviewTile(review: r),
                        if (list.length > 3)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Tappable(
                              onTap: () => setState(() => _showAll = !_showAll),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                child: Text(
                                  _showAll ? 'اعرض أقل' : 'كل التقييمات (${list.length})',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 28),
              ]),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BookBar(place: place),
    );
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.place});
  final Place place;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final photos = widget.place.photos;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (photos.isEmpty)
          PlaceImage(url: null, fallback: widget.place.color)
        else
          PageView.builder(
            itemCount: photos.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => PlaceImage(url: photos[i], fallback: widget.place.color),
          ),
        // Keeps the status bar and the round buttons readable on any photo.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.35],
                colors: [Color(0x66000000), Color(0x00000000)],
              ),
            ),
          ),
        ),
        if (photos.length > 1)
          PositionedDirectional(
            end: 14,
            bottom: 14,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(12)),
                child: Text(
                  '${_page + 1} / ${photos.length}',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ),
            ),
          ),
      ],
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
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: Tappable(
        label: label,
        onTap: onTap,
        child: SizedBox(
          width: 72,
          child: Column(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: const BoxDecoration(color: AppColors.fill, shape: BoxShape.circle),
                child: Icon(icon, size: 22, color: AppColors.label),
              ),
              const SizedBox(height: 6),
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.icon});
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final i = icon;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(color: AppColors.fill, borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (i != null) ...[Icon(i, size: 14, color: AppColors.secondary), const SizedBox(width: 5)],
          Text(text, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }
}

class _ReviewsSummary extends StatelessWidget {
  const _ReviewsSummary({required this.place});
  final Place place;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'التقييم ${place.rating.toStringAsFixed(1)} من 5، ${formatCount(place.reviewCount)} تقييم',
      excludeSemantics: true,
      child: Row(
        children: [
          Text(place.rating.toStringAsFixed(1), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700, height: 1)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('آراء الزباين', style: Txt.title3),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Stars(value: place.rating, size: 16),
                    const SizedBox(width: 6),
                    Text('${formatCount(place.reviewCount)} تقييم', style: Txt.footnote),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});
  final Review review;

  @override
  Widget build(BuildContext context) {
    final repo = repoOf(context);
    final photo = review.photoPath;
    final video = review.videoPath;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.separator, width: 0.5))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(name: review.authorName, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(review.authorName, style: Txt.headline),
                    Text(relativeDay(review.createdAt, DateTime.now()), style: Txt.footnote),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(label: '${review.rating} من 5', excludeSemantics: true, child: Stars(value: review.rating.toDouble(), size: 15)),
          const SizedBox(height: 6),
          Text(review.body, style: Txt.callout),
          if (photo != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                repo.mediaUrl(photo),
                height: 180,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox(),
              ),
            ),
          ],
          if (video != null)
            Tappable(
              label: 'شوف الفيديو',
              onTap: () => launchUrl(Uri.parse(repo.mediaUrl(video)), mode: LaunchMode.externalApplication),
              child: const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(CupertinoIcons.play_circle_fill, size: 22),
                    SizedBox(width: 6),
                    Text('شوف الفيديو', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BookBar extends StatelessWidget {
  const _BookBar({required this.place});
  final Place place;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.bg,
        border: Border(top: BorderSide(color: AppColors.separator, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.pad, 10, Gap.pad, 10),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الحجز ببلاش', style: Txt.headline),
                    Text('المكان يأكد حجزك', style: Txt.footnote),
                  ],
                ),
              ),
              SizedBox(
                width: 170,
                child: FilledButton(
                  onPressed: () async {
                    final ok = await showBookingSheet(context, place);
                    if (ok == true && context.mounted) toast(context, 'انرسل طلب الحجز. تابعه من حسابي ← حجوزاتي');
                  },
                  child: const Text('احجز طاولة'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
