import 'package:yalla_netla3/widgets/moderation.dart';
import 'package:yalla_netla3/widgets/app_motion.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:yalla_netla3/widgets/outly.dart';
import 'package:share_plus/share_plus.dart';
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

class PlaceScreen extends StatefulWidget {
  const PlaceScreen({super.key, required this.placeId});
  final String placeId;

  @override
  State<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends State<PlaceScreen> with RefreshReviews<PlaceScreen> {
  @override
  void reloadReviews() {
    setState(() => _reviews = _loadReviews());
  }

  final _scroll = ScrollController();
  late Future<List<Review>> _reviews;
  late Future<List<MenuItem>> _menu;
  bool _showAll = false;
  int _tab = 0;
  bool _photosOnly = false;
  bool _highest = false;
  int? _stars;

  @override
  void initState() {
    super.initState();
    _reviews = _loadReviews();
    _menu = repoOf(context).menu(widget.placeId).catchError((_) => <MenuItem>[]);
    repoOf(context).logEvent(widget.placeId, 'view');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AppState>().recordVisit(widget.placeId);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<List<Review>> _loadReviews() => repoOf(context).reviewsFor(widget.placeId, limit: 50);

  void _selectTab(int tab) {
    if (_tab == tab) return;
    setState(() => _tab = tab);
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(0);
    } else if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
  }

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

  String _hours(Place p, int day) {
    final h = p.hours[day];
    return h == null ? (isEn ? 'Closed' : 'مغلق') : '${h.$1} – ${h.$2}';
  }

  void _share(Place p) {
    final box = context.findRenderObject() as RenderBox;
    final query = p.hasLocation ? '${p.lat},${p.lng}' : '${p.name}, ${p.area}, Baghdad';
    SharePlus.instance.share(ShareParams(
        text:
            '${p.name} · ${p.area} https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}',
        sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size));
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
                      Text(tr('هذا المكان مو موجود.'), style: Txt.headline),
                      const SizedBox(height: 16),
                      OutlinedButton(onPressed: () => context.go('/'), child: Text(tr('ارجع للرئيسية'))),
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
          SliverToBoxAdapter(
              child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  height: (MediaQuery.sizeOf(context).width * (_tab == 1 ? .52 : .69))
                      .clamp(175.0, (MediaQuery.sizeOf(context).height * .57).clamp(180.0, 390.0)),
                  child: Stack(fit: StackFit.expand, children: [
                    _Gallery(place: place),
                    if (_tab == 1)
                      PositionedDirectional(
                          start: 18,
                          end: 18,
                          bottom: 14,
                          child: IgnorePointer(
                              child: Text(isEn ? 'Reviews & Ratings' : 'التقييمات والآراء',
                                  style: Txt.title2.copyWith(
                                      color: Colors.white,
                                      shadows: const [Shadow(color: Colors.black, blurRadius: 8)])))),
                    Positioned(
                        top: MediaQuery.paddingOf(context).top + 6,
                        left: 12 + MediaQuery.paddingOf(context).left,
                        right: 12 + MediaQuery.paddingOf(context).right,
                        child: Row(children: [
                          GlassIconButton(
                              symbol: Directionality.of(context) == TextDirection.rtl
                                  ? 'chevron.right'
                                  : 'chevron.left',
                              fallback: Icons.arrow_back_ios_new_rounded,
                              label: MaterialLocalizations.of(context).backButtonTooltip,
                              onPressed: () {
                                if (_tab != 0) {
                                  _selectTab(0);
                                } else {
                                  _back();
                                }
                              }),
                          const Spacer(),
                          GlassIconButton(
                              symbol: 'square.and.arrow.up',
                              fallback: Icons.ios_share,
                              label: isEn ? 'Share' : 'مشاركة',
                              onPressed: () => _share(place)),
                          const SizedBox(width: 6),
                          HeartButton(place: place, glass: true, size: 44)
                        ]))
                  ]))),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Gap.pad, 18, Gap.pad, 0),
            sliver: SectionReveal(
              key: ValueKey(_tab),
              sliver: true,
              child: SliverList(
                  delegate: SliverChildListDelegate([
                if (_tab != 1) ...[
                  Text(place.name,
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, height: 1.22)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    InkWell(
                        onTap: () {
                          _selectTab(1);
                        },
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.star_rounded, color: AppColors.star, size: 21),
                          if (place.reviewCount > 0)
                            Text(' ${place.rating.toStringAsFixed(1)}  ', style: Txt.headline),
                          Flexible(
                              child: Text(
                                  place.reviewCount == 0
                                      ? (isEn ? 'New' : 'جديد')
                                      : (isEn
                                          ? '${formatCount(place.reviewCount)} reviews'
                                          : '${formatCount(place.reviewCount)} تقييم'),
                                  style: Txt.footnote.copyWith(decoration: TextDecoration.underline)))
                        ])),
                    Text('│ ${place.typeLabel}', style: Txt.footnote),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.location_on, size: 16, color: AppColors.accentInk),
                      Flexible(child: Text(place.area, style: Txt.footnote))
                    ])
                  ]),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    if (place.hours.isNotEmpty)
                      Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                              color: AppColors.accentTint, borderRadius: BorderRadius.circular(20)),
                          child: OpenStatusText(place)),
                    if (place.price.isNotEmpty)
                      Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: panel(color: AppColors.fill),
                          child: Text(place.price, style: Txt.footnote))
                  ]),
                  if (rank > 0 && total > 1)
                    Text(trf('#{0} من {1} {2} ببغداد', [rank, total, plural]), style: Txt.footnote),
                  if (place.hours.isEmpty && open != null && open.trim().isNotEmpty)
                    Text(trf('مفتوح لحد {0}', [open]),
                        style:
                            TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.accentInk)),
                  if (place.pricePerPerson != null) ...[
                    const SizedBox(height: 2),
                    Text(spendLabel(place.pricePerPerson!),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ],
                  const SizedBox(height: 20),
                  LayoutBuilder(
                      builder: (context, box) => Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _Action(
                              icon: directionsIcon,
                              label: tr('الاتجاهات'),
                              onTap: () {
                                repoOf(context).logEvent(place.id, 'directions');
                                openDirections(context, place);
                              },
                            ),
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
                                icon: Icons.restaurant_menu_rounded,
                                label: isEn ? 'Menu' : 'المنيو',
                                onTap: () async {
                                  final items = await _menu;
                                  if (context.mounted) showMenuSheet(context, place, items);
                                }),
                            _Action(
                                icon: Icons.rate_review_outlined,
                                label: isEn ? 'Write review' : 'اكتب تقييم',
                                onTap: () => _writeReview(place)),
                          ].map((item) => SizedBox(width: (box.maxWidth - 18) / 4, child: item)).toList())),
                  const SizedBox(height: 12),
                  if (place.hours.isNotEmpty) ...[
                    Container(
                        decoration: panel(),
                        child: Material(
                            type: MaterialType.transparency,
                            child: ExpansionTile(
                                leading: const Icon(Icons.schedule),
                                title: Text(isEn ? 'Today’s hours' : 'دوام اليوم', style: Txt.headline),
                                subtitle: Text(_hours(
                                    place, DateTime.now().toUtc().add(const Duration(hours: 3)).weekday)),
                                children: [
                                  for (int d = 1; d <= 7; d++)
                                    ListTile(
                                        title: Text(weekdayName(DateTime(2024, 1, d))),
                                        trailing: Text(_hours(place, d)))
                                ])))
                  ],
                  const SizedBox(height: 14),
                  Container(
                      decoration: panel(radius: 24),
                      padding: const EdgeInsets.all(3),
                      child: Row(children: [
                        for (final (index, t)
                            in (isEn ? ['Overview', 'Reviews', 'Photos'] : ['نبذة', 'التقييمات', 'الصور'])
                                .indexed)
                          Expanded(
                              child: InkWell(
                                  onTap: () {
                                    _selectTab(index);
                                  },
                                  child: Container(
                                      alignment: Alignment.center,
                                      padding: const EdgeInsets.symmetric(vertical: 9),
                                      decoration: BoxDecoration(
                                          color: index == _tab ? AppColors.accent : null,
                                          borderRadius: BorderRadius.circular(22)),
                                      child: FittedBox(
                                          child: Text(t,
                                              style: Txt.footnote.copyWith(
                                                  color: index == _tab ? Colors.white : AppColors.label))))))
                      ])),
                ],
                if (_tab == 2) ...[
                  if (place.photos.isEmpty)
                    Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(isEn ? 'No photos yet' : 'ماكو صور بعد')),
                  for (final url in place.photos)
                    Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: PlaceImage(url: url, fallback: place.color, height: 210, radius: 14))
                ],
                if (_tab == 0) ...[
                  for (final o in offers) ...[
                    const SizedBox(height: 18),
                    _OfferStrip(offer: o),
                  ],
                  const SizedBox(height: 22),
                  const Divider(height: 0.5),
                  if (place.amenities.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(tr('الخدمات'), style: Txt.title3),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                          for (final a in place.amenities)
                            Container(
                                width: 74,
                                height: 78,
                                margin: const EdgeInsetsDirectional.only(end: 5),
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                    color: AppColors.fill, borderRadius: BorderRadius.circular(12)),
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Icon(a.icon, size: 22),
                                  const SizedBox(height: 4),
                                  Text(
                                      a == Amenity.wifi && place.wifiMbps != null
                                          ? '${a.label} ${place.wifiMbps} Mbps'
                                          : a.label,
                                      textAlign: TextAlign.center,
                                      style: Txt.caption,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis)
                                ]))
                        ])),
                    const SizedBox(height: 20),
                    const Divider(height: 0.5),
                  ],
                  if (whatsapp != null && whatsapp.isNotEmpty)
                    Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: _Action(
                          icon: AppIcons.chat_bubble_text_fill,
                          label: tr('واتساب'),
                          onTap: () {
                            repoOf(context).logEvent(place.id, 'whatsapp');
                            _open(Uri.parse(
                              'https://wa.me/$whatsapp?text=${Uri.encodeComponent('مرحبا، شفت ${place.name} على تطبيق وين نطلع وأريد أستفسر')}',
                            ));
                          },
                        )),
                  FutureBuilder<List<MenuItem>>(
                    future: _menu,
                    builder: (context, snap) {
                      final items = snap.data ?? const <MenuItem>[];
                      if (items.isEmpty) return const SizedBox.shrink();
                      final top = [...items.where((i) => i.popular), ...items.where((i) => !i.popular)]
                          .take(3)
                          .toList();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(child: Text(tr('المنيو'), style: Txt.title3)),
                              Tappable(
                                label: tr('كل المنيو'),
                                onTap: () => showMenuSheet(context, place, items),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  child: Text(
                                    trf('كل المنيو ({0})', [(items.length)]),
                                    style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        decoration: TextDecoration.underline),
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
                    Text(tr('فعاليات جاية'), style: Txt.title3),
                    const SizedBox(height: 10),
                    for (final e in events)
                      Padding(padding: const EdgeInsets.only(bottom: 10), child: EventCard(event: e)),
                    const SizedBox(height: 10),
                    const Divider(height: 0.5),
                  ],
                  if (place.tags.isNotEmpty || place.moods.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(tr('عن المكان'), style: Txt.title3),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final t in place.tags) _Tag(t),
                        for (final m in place.moods)
                          _Tag(trf('يناسب {0}', [(m.audience)]), icon: AppIcons.person_2_fill),
                      ],
                    ),
                    const SizedBox(height: 20),
                    const Divider(height: 0.5),
                  ],
                  const SizedBox(height: 20),
                  Text(tr('الموقع'), style: Txt.title3),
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
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            tr('الاتجاهات'),
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Divider(height: 0.5),
                  const SizedBox(height: 20),
                  TextButton(
                      onPressed: () {
                        _selectTab(1);
                      },
                      child: Text(isEn ? 'Reviews & Ratings →' : 'التقييمات والآراء ←')),
                ],
                if (_tab == 1) ...[
                  Container(
                      decoration: panel(),
                      padding: const EdgeInsets.all(12),
                      child: _ReviewsSummary(place: place)),
                  _Highlights(place: place),
                  const SizedBox(height: 14),
                  FutureBuilder<List<Review>>(
                    future: _reviews,
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Padding(
                            padding: EdgeInsets.all(24), child: CupertinoActivityIndicator());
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
                      final filtered = list
                          .where((r) =>
                              (!_photosOnly || r.photoPath != null) && (_stars == null || r.rating == _stars))
                          .toList();
                      if (_highest) filtered.sort((a, b) => b.rating.compareTo(a.rating));
                      final shown = _showAll ? filtered : filtered.take(3).toList();
                      final photos = list.map((r) => r.photoPath).whereType<String>().toList();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                              decoration: panel(),
                              padding: const EdgeInsets.all(12),
                              child: Column(children: [
                                Text(
                                    isEn
                                        ? 'Rating breakdown (${list.length})'
                                        : 'توزيع التقييمات (${list.length})',
                                    style: Txt.footnote),
                                for (int n = 5; n > 0; n--)
                                  Builder(builder: (_) {
                                    final ratio = list.where((r) => r.rating == n).length / list.length;
                                    return InkWell(
                                        onTap: () => setState(() => _stars = _stars == n ? null : n),
                                        child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 4),
                                            child: Row(children: [
                                              Text('$n ⭐  '),
                                              Expanded(
                                                  child: LinearProgressIndicator(
                                                      value: ratio,
                                                      color: _stars == n
                                                          ? AppColors.accent
                                                          : const Color(0xffb1ce00),
                                                      backgroundColor: AppColors.fillStrong,
                                                      borderRadius: BorderRadius.circular(8),
                                                      minHeight: 8)),
                                              SizedBox(
                                                  width: 46,
                                                  child: Text('${(ratio * 100).round()}%',
                                                      textAlign: TextAlign.end))
                                            ])));
                                  })
                              ])),
                          Wrap(spacing: 6, children: [
                            ChoiceChip(
                                label: Text(isEn ? 'All Reviews' : 'الكل'),
                                selected: !_photosOnly && _stars == null,
                                onSelected: (_) => setState(() {
                                      _photosOnly = false;
                                      _stars = null;
                                    })),
                            FilterChip(
                                label: Text(isEn ? 'With Photos' : 'ويا صور'),
                                selected: _photosOnly,
                                onSelected: (b) => setState(() => _photosOnly = b)),
                            ActionChip(
                                avatar: const Icon(Icons.sort, size: 16),
                                label: Text(
                                    _highest ? (isEn ? 'Highest' : 'الأعلى') : (isEn ? 'Recent' : 'الأحدث')),
                                onPressed: () => setState(() => _highest = !_highest))
                          ]),
                          if (photos.isNotEmpty) ...[
                            Text(isEn ? 'User Photos' : 'صور الزوّار', style: Txt.title3),
                            SizedBox(
                                height: 86,
                                child: ListView(scrollDirection: Axis.horizontal, children: [
                                  for (final photo in photos)
                                    Padding(
                                        padding: const EdgeInsets.all(3),
                                        child: PlaceImage(
                                            url: repoOf(context).mediaUrl(photo),
                                            fallback: place.color,
                                            width: 80,
                                            radius: 12))
                                ]))
                          ],
                          Text('${isEn ? "Reviews" : "التقييمات"} (${filtered.length})', style: Txt.title3),
                          const SafetyLinks(),
                          for (final r in shown) _ReviewTile(review: r),
                          if (filtered.length > 3)
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Tappable(
                                onTap: () => setState(() => _showAll = !_showAll),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  child: Text(
                                    _showAll
                                        ? tr('اعرض أقل')
                                        : trf('كل التقييمات ({0})', [(filtered.length)]),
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
                ],
                const SizedBox(height: 28),
              ])),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _tab == 1
          ? SafeArea(
              child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: FilledButton.icon(
                      onPressed: () => _writeReview(place),
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(tr('اكتب تقييم')))))
          : _BookBar(place: place),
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
          ColoredBox(
              color: widget.place.color,
              child: Center(child: Icon(widget.place.category.icon, size: 58, color: Colors.white70)))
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
                decoration:
                    BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(12)),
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
        child: Builder(builder: (context) {
          final primary = icon == directionsIcon;
          final ink = primary ? Colors.white : AppColors.label;
          return Container(
              width: (MediaQuery.sizeOf(context).width - 64) / 4,
              decoration: panel(color: primary ? AppColors.accent : AppColors.fill, radius: 12),
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
              child: Column(children: [
                Icon(icon, size: 20, color: ink),
                FittedBox(child: Text(label, style: Txt.caption.copyWith(color: ink)))
              ]));
        }),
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
          Text(tr('آراء الزباين'), style: Txt.title3),
          const SizedBox(height: 4),
          Text(tr('بعده ماكو تقييمات. كون أول واحد يقيّم هالمكان.'), style: Txt.secondary),
        ],
      );
    }
    return Semantics(
      label: trf('التقييم {0} من 5، {1} تقييم',
          [(place.rating.toStringAsFixed(1)), (formatCount(place.reviewCount))]),
      excludeSemantics: true,
      child: Row(
        children: [
          Text(place.rating.toStringAsFixed(1),
              style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700, height: 1)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('آراء الزباين'), style: Txt.title3),
                const SizedBox(height: 4),
                Wrap(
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
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: panel(),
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
              SafetyMenu(review),
            ],
          ),
          const SizedBox(height: 10),
          Semantics(
              label: trf('{0} من 5', [(review.rating)]),
              excludeSemantics: true,
              child: Stars(value: review.rating.toDouble(), size: 15)),
          const SizedBox(height: 6),
          Text(review.body, style: Txt.callout),
          if (review.liked.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(trf('عجبه: {0}', [(review.liked.join(tr('، ')))]),
                  style: TextStyle(fontSize: 13, color: AppColors.accentInk)),
            ),
          if (review.disliked.isNotEmpty)
            Text(trf('ما عجبه: {0}', [(review.disliked.join(tr('، ')))]),
                style: TextStyle(fontSize: 13, color: AppColors.amberInk)),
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
              child: Padding(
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
                  Text(tr('رد المكان'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  SafetyMenu(review, reply: true),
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
                  Text(
                      offer.minPoints > 0
                          ? trf('من {0} نقطة', [(formatCount(offer.minPoints))])
                          : tr('لكل الأعضاء · مرة باليوم'),
                      style: Txt.footnote),
                ],
              ),
            ),
            Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.label, borderRadius: BorderRadius.circular(17)),
              child: Text(tr('خذ الكود'),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.onLabel)),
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
    final aspects = [
      for (final a in Aspect.values)
        if (place.aspects[a] != null) (a, place.aspects[a]!)
    ];
    if (good.isEmpty && bad.isEmpty && aspects.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.grouped, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tr('شنو يگولون الناس'), style: Txt.headline),
          if (good.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: tr('يمدحون: '),
                      style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.accentInk)),
                  TextSpan(text: good.join(tr('، '))),
                ]),
                style: const TextStyle(fontSize: 14)),
          ],
          if (bad.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: tr('ينتقدون: '),
                      style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.amberInk)),
                  TextSpan(text: bad.join(tr('، '))),
                ]),
                style: const TextStyle(fontSize: 14)),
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
                      Text(v.toStringAsFixed(1),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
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
              // Keep direct contact available when there is no booking team.
              Semantics(
                label: tr('اطلب تكسي'),
                excludeSemantics: true,
                child: OutlinedButton.icon(
                  onPressed: () => showTaxiSheet(context, place),
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16)),
                  icon: const Icon(AppIcons.car_fill, size: 18),
                  label: Text(tr('تكسي'), maxLines: 1),
                ),
              ),
              const SizedBox(width: 10),
              if (!place.acceptsBookings)
                Expanded(child: FilledButton.icon(
                  icon:Icon(place.phone?.trim().isNotEmpty==true ? Icons.phone_outlined : Icons.near_me_outlined),
                  onPressed: () async {
                    final phone=place.phone?.trim() ?? '';
                    if(phone.isNotEmpty){
                      final ok=await launchUrl(Uri(scheme:'tel',path:phone));
                      if(!ok && context.mounted) toast(context,phone);
                    }else{
                      await openDirections(context,place);
                    }
                  },
                  label:Text(place.phone?.trim().isNotEmpty==true ? (isEn?'Call venue':'اتصل بالمكان') : (isEn?'Directions':'الاتجاهات'),
                    maxLines:1,overflow:TextOverflow.ellipsis)))
              else Expanded(
                child: FilledButton(
                  onPressed: () async {
                    final ok = await showBookingSheet(context, place);
                    if (ok == true && context.mounted)
                      toast(context, tr('انرسل طلب الحجز. تابعه من حسابي ← حجوزاتي'));
                  },
                  child: Text(tr('احجز طاولة · ببلاش'), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
