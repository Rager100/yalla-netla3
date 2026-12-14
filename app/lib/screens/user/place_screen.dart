import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_map.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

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
  late Future<List<MenuItem>> _menu;
  bool _showAll = false;
  bool _collapsed = false;

  @override
  void initState() {
    super.initState();
    _reviews = _loadReviews();
    _menu = repoOf(context).menu(widget.placeId).catchError((_) => <MenuItem>[]);
    repoOf(context).logEvent(widget.placeId, 'view');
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
    if (!ok && mounted) toast(context, tr('ما گدرنا نفتح الرابط'));
  }

  Future<void> _writeReview(Place place) async {
    final pts = await showReviewSheet(context, placeId: place.id);
    if (pts != null && mounted) {
      setState(() => _reviews = _loadReviews());
      toast(context, trf('شكراً! ربحت {0} نقطة', [pts]));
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
                      Icon(AppIcons.map_pin_ellipse, size: 40, color: AppColors.secondary),
                      const SizedBox(height: 12),
                      const Text(tr('هذا المكان مو موجود.'), style: Txt.headline),
                      const SizedBox(height: 16),
                      OutlinedButton(onPressed: () => context.go('/'), child: const Text(tr('ارجع للرئيسية'))),
                    ],
                  ),
                ),
        ),
      );
    }

    final (rank, total) = categoryRank(app.places, place);
    final plural = place.category == PlaceCategory.entertainment ? tr('أماكن ترفيه') : place.category.label;
    final phone = place.phone;
    final whatsapp = place.whatsapp;
    final offers = app.offersFor(place.id);
    final events = app.eventsFor(place.id);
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
            leading: Center(
              child: RoundIconButton(
                icon: AppIcons.left_chevron,
                symbol: Directionality.of(context) == TextDirection.rtl ? 'chevron.right' : 'chevron.left',
                label: tr('رجوع'),
                onTap: _back,
                size: 34,
              ),
            ),
            leadingWidth: 64,
            title: AnimatedOpacity(
              opacity: _collapsed ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            actions: [HeartButton(place: place, glass: true), const SizedBox(width: 8)],
            shape: _collapsed ? Border(bottom: BorderSide(color: AppColors.separator, width: 0.5)) : null,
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
                if (rank > 0 && total > 1) ...[
                  const SizedBox(height: 4),
                  Text(trf('#{0} من {1} {2} ببغداد', [rank, total, plural]), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 4),
                Text('${place.typeLabel} · ${place.area}', style: Txt.secondary),
                const SizedBox(height: 6),
                OpenStatusText(place, size: 15),
                if (place.hours.isEmpty && open != null && open.trim().isNotEmpty)
                  Text(trf('مفتوح لحد {0}', [open]), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.accentInk)),
                if (place.pricePerPerson != null) ...[
                  const SizedBox(height: 2),
                  Text(spendLabel(place.pricePerPerson!), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _Action(
                      icon: AppIcons.phone_fill,
                      label: tr('اتصال'),
                      onTap: phone == null || phone.isEmpty
                          ? null
                          : () {
                              repoOf(context).logEvent(place.id, 'call');
                              _open(Uri(scheme: 'tel', path: phone));
                            },
                    ),
                    _Action(
                      icon: AppIcons.chat_bubble_text_fill,
                      label: tr('واتساب'),
                      onTap: whatsapp == null || whatsapp.isEmpty
                          ? null
                          : () {
                              repoOf(context).logEvent(place.id, 'whatsapp');
                              _open(Uri.parse(
                                'https://wa.me/$whatsapp?text=${Uri.encodeComponent('مرحبا، شفت ${place.name} على تطبيق وين نطلع وأريد أستفسر')}',
                              ));
                            },
                    ),
                    _Action(
                      icon: directionsIcon,
                      label: tr('الاتجاهات'),
                      onTap: () {
                        repoOf(context).logEvent(place.id, 'directions');
                        openDirections(context, place);
                      },
                    ),
                    _Action(
                      icon: AppIcons.doc_text_fill,
                      label: tr('المنيو'),
                      onTap: () async {
                        final items = await _menu;
                        if (context.mounted) showMenuSheet(context, place, items);
                      },
                    ),
                  ],
                ),
                for (final o in offers) ...[
                  const SizedBox(height: 18),
                  _OfferStrip(offer: o),
                ],
                const SizedBox(height: 22),
                const Divider(height: 0.5),
                if (place.amenities.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text(tr('الخدمات'), style: Txt.title3),
                  const SizedBox(height: 10),
                  AmenityChips(place),
                  const SizedBox(height: 20),
                  const Divider(height: 0.5),
                ],
                FutureBuilder<List<MenuItem>>(
                  future: _menu,
                  builder: (context, snap) {
                    final items = snap.data ?? const <MenuItem>[];
                    if (items.isEmpty) return const SizedBox.shrink();
                    final top = [...items.where((i) => i.popular), ...items.where((i) => !i.popular)].take(3).toList();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            const Expanded(child: Text(tr('المنيو'), style: Txt.title3)),
                            Tappable(
                              label: tr('كل المنيو'),
                              onTap: () => showMenuSheet(context, place, items),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  trf('كل المنيو ({0})', [(items.length)]),
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
                                ),
                              ),
                            ),
                          ],
                        ),
                        for (final i in top) MenuRow(item: i),
                        const SizedBox(height: 14),
                        const Divider(height: 0.5),
                      ],
                    );
                  },
                ),
                if (events.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text(tr('فعاليات جاية'), style: Txt.title3),
                  const SizedBox(height: 10),
                  for (final e in events) Padding(padding: const EdgeInsets.only(bottom: 10), child: EventCard(event: e)),
                  const SizedBox(height: 10),
                  const Divider(height: 0.5),
                ],
                if (place.tags.isNotEmpty || place.moods.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text(tr('عن المكان'), style: Txt.title3),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in place.tags) _Tag(t),
                      for (final m in place.moods) _Tag(trf('يناسب {0}', [(m.audience)]), icon: AppIcons.person_2_fill),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Divider(height: 0.5),
                ],
                const SizedBox(height: 20),
                const Text(tr('الموقع'), style: Txt.title3),
                const SizedBox(height: 10),
                Tappable(
                  label: trf('افتح {0} بالخرائط', [(place.name)]),
                  onTap: () => openDirections(context, place),
                  child: MiniMap(places: [place], focus: place, height: 170, zoom: 15),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(AppIcons.location_fill, size: 16, color: AppColors.secondary),
                    const SizedBox(width: 6),
                    Expanded(child: Text(trf('{0}، بغداد', [(place.area)]), style: Txt.secondary)),
                    Tappable(
                      label: tr('الاتجاهات'),
                      onTap: () => openDirections(context, place),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          tr('الاتجاهات'),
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
                _Highlights(place: place),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _writeReview(place),
                  icon: const Icon(AppIcons.square_pencil, size: 19),
                  label: const Text(tr('اكتب تقييم')),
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
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(tr('ماكو تقييمات بالتطبيق بعد. كون أول واحد!'), style: Txt.secondary),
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
                                  _showAll ? tr('اعرض أقل') : trf('كل التقييمات ({0})', [(list.length)]),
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
                decoration: BoxDecoration(color: AppColors.fill, shape: BoxShape.circle),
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
    if (place.reviewCount == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(tr('آراء الزباين'), style: Txt.title3),
          const SizedBox(height: 4),
          Text(tr('بعده ماكو تقييمات. كون أول واحد يقيّم هالمكان.'), style: Txt.secondary),
        ],
      );
    }
    return Semantics(
      label: trf('التقييم {0} من 5، {1} تقييم', [(place.rating.toStringAsFixed(1)), (formatCount(place.reviewCount))]),
      excludeSemantics: true,
      child: Row(
        children: [
          Text(place.rating.toStringAsFixed(1), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700, height: 1)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(tr('آراء الزباين'), style: Txt.title3),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Stars(value: place.rating, size: 16),
                    const SizedBox(width: 6),
                    Text(trf('{0} تقييم', [(formatCount(place.reviewCount))]), style: Txt.footnote),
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
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.separator, width: 0.5))),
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
              if (review.verified) const VerifiedBadge(),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(label: trf('{0} من 5', [(review.rating)]), excludeSemantics: true, child: Stars(value: review.rating.toDouble(), size: 15)),
          const SizedBox(height: 6),
          Text(review.body, style: Txt.callout),
          if (review.liked.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(trf('عجبه: {0}', [(review.liked.join(tr('، ')))]), style: TextStyle(fontSize: 13, color: AppColors.accentInk)),
            ),
          if (review.disliked.isNotEmpty)
            Text(trf('ما عجبه: {0}', [(review.disliked.join(tr('، ')))]), style: TextStyle(fontSize: 13, color: AppColors.amberInk)),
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
              label: tr('شوف الفيديو'),
              onTap: () => launchUrl(Uri.parse(repo.mediaUrl(video)), mode: LaunchMode.externalApplication),
              child: const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(AppIcons.play_circle_fill, size: 22),
                    SizedBox(width: 6),
                    Text(tr('شوف الفيديو'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          if (review.reply != null)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.grouped, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(tr('رد المكان'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(review.reply!.body, style: Txt.subhead),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A live offer at this place, with the button to take a code.
class _OfferStrip extends StatelessWidget {
  const _OfferStrip({required this.offer});
  final Offer offer;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: trf('عرض: {0}', [(offer.title)]),
      onTap: () => showOfferSheet(context, offer),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(color: AppColors.accentTint, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Icon(AppIcons.gift_fill, color: AppColors.accentInk),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(offer.title, style: Txt.headline),
                  Text(offer.minPoints > 0 ? trf('من {0} نقطة', [(formatCount(offer.minPoints))]) : tr('لكل الأعضاء · مرة باليوم'), style: Txt.footnote),
                ],
              ),
            ),
            Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.label, borderRadius: BorderRadius.circular(17)),
              child: Text(tr('خذ الكود'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.onLabel)),
            ),
          ],
        ),
      ),
    );
  }
}

/// "يمدحون / ينتقدون" from what reviewers ticked, plus the four aspect bars.
class _Highlights extends StatelessWidget {
  const _Highlights({required this.place});
  final Place place;

  @override
  Widget build(BuildContext context) {
    final good = topTags(place.likedCounts, 3);
    final bad = topTags(place.dislikedCounts, 2);
    final aspects = [for (final a in Aspect.values) if (place.aspects[a] != null) (a, place.aspects[a]!)];
    if (good.isEmpty && bad.isEmpty && aspects.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.grouped, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(tr('شنو يگولون الناس'), style: Txt.headline),
          if (good.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text.rich(TextSpan(children: [
              TextSpan(text: tr('يمدحون: '), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.accentInk)),
              TextSpan(text: good.join(tr('، '))),
            ]), style: const TextStyle(fontSize: 14)),
          ],
          if (bad.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text.rich(TextSpan(children: [
              TextSpan(text: tr('ينتقدون: '), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.amberInk)),
              TextSpan(text: bad.join(tr('، '))),
            ]), style: const TextStyle(fontSize: 14)),
          ],
          if (aspects.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final (a, v) in aspects)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Semantics(
                  label: trf('{0} {1} من 5', [(a.label), (v.toStringAsFixed(1))]),
                  excludeSemantics: true,
                  child: Row(
                    children: [
                      SizedBox(width: 64, child: Text(a.label, style: const TextStyle(fontSize: 14))),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: (v / 5).clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: AppColors.fillStrong,
                            color: AppColors.star,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(v.toStringAsFixed(1), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
          ],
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
      decoration: BoxDecoration(
        color: AppColors.bg,
        border: Border(top: BorderSide(color: AppColors.separator, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.pad, 10, Gap.pad, 10),
          child: Row(
            children: [
              // Short label, natural width: the booking button keeps the rest of the row.
              Semantics(
                label: tr('اطلب تكسي'),
                excludeSemantics: true,
                child: OutlinedButton.icon(
                  onPressed: () => showTaxiSheet(context, place),
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16)),
                  icon: const Icon(AppIcons.car_fill, size: 18),
                  label: const Text(tr('تكسي'), maxLines: 1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () async {
                    final ok = await showBookingSheet(context, place);
                    if (ok == true && context.mounted) toast(context, tr('انرسل طلب الحجز. تابعه من حسابي ← حجوزاتي'));
                  },
                  child: const Text(tr('احجز طاولة · ببلاش'), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
