import 'dart:ui' show ImageFilter;
import 'package:flutter/services.dart';
import 'package:yalla_netla3/widgets/glass_surface.dart';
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
import 'package:yalla_netla3/screens/admin/edit_mode.dart';
import 'package:yalla_netla3/screens/owner/owner_screen.dart';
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
  String? _tag;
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
      toast(context, reviewThanks(pts));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final place = app.placeById(widget.placeId);
    final editing = app.editing;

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

    final fav = context.select<AppState, bool>((a) => a.favorites.contains(place.id));
    final reduced = MediaQuery.disableAnimationsOf(context);
    final width = MediaQuery.sizeOf(context).width;

    return Scaffold(
      extendBody: true,
      body: CustomScrollView(
        controller: _scroll,
        slivers: [
          SliverToBoxAdapter(
              child: SafeArea(
                  bottom: false,
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        const OutlyHeader(),
                        const SizedBox(height: 6),
                        Row(children: [
                          _BackCircle(onTap: () => _tab != 0 ? _selectTab(0) : _back()),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Text(
                                  _tab == 1
                                      ? (isEn ? 'Reviews & Ratings' : 'التقييمات والآراء')
                                      : (isEn ? 'Place Details' : 'تفاصيل المكان'),
                                  style: Txt.title3,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis)),
                        ]),
                        const SizedBox(height: 12),
                        AnimatedContainer(
                            duration: reduced ? Duration.zero : const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            height: (width * (_tab == 1 ? .36 : .52))
                                .clamp(130.0, (MediaQuery.sizeOf(context).height * .5).clamp(140.0, 340.0)),
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(26),
                                boxShadow: const [
                                  BoxShadow(color: Color(0x26071A4D), blurRadius: 18, offset: Offset(0, 8))
                                ]),
                            child: Stack(fit: StackFit.expand, children: [
                              _Gallery(place: place, dots: _tab != 1),
                              if (_tab == 1)
                                PositionedDirectional(
                                    start: 18,
                                    end: 70,
                                    bottom: 16,
                                    child: IgnorePointer(
                                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(place.name,
                                          style: Txt.title1.copyWith(color: Colors.white),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                      Text(
                                          [place.typeLabel, place.area].where((t) => t.isNotEmpty).join('  ·  '),
                                          style: Txt.footnote.copyWith(color: Colors.white),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                    ]))),
                              PositionedDirectional(
                                  top: 8,
                                  end: 8,
                                  child: Flex(
                                      direction: _tab == 1 ? Axis.vertical : Axis.horizontal,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        HeartButton(place: place, size: 40),
                                        _PhotoButton(
                                            icon: Icons.ios_share,
                                            label: isEn ? 'Share' : 'مشاركة',
                                            onTap: () => _share(place)),
                                      ])),
                            ])),
                      ])))),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            sliver: SectionReveal(
              key: ValueKey(_tab),
              sliver: true,
              child: SliverList(
                  delegate: SliverChildListDelegate([
                if (_tab != 1) ...[
                  Text(place.name, style: Txt.largeTitle.copyWith(fontSize: 32)),
                  PlaceTools(place),
                  const SizedBox(height: 4),
                  Wrap(spacing: 10, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Tappable(
                        label: isEn ? 'Reviews' : 'التقييمات',
                        onTap: () => _selectTab(1),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.star_rounded, color: AppColors.star, size: 22),
                          if (place.reviewCount > 0)
                            Text(' ${place.rating.toStringAsFixed(1)} ', style: Txt.headline),
                          Text(
                              place.reviewCount == 0
                                  ? (isEn ? 'New' : 'جديد')
                                  : '(${trf('{0} تقييم', [formatCount(place.reviewCount)])})',
                              style: Txt.footnote)
                        ])),
                    if (place.typeLabel.isNotEmpty) _Meta(place.category.icon, place.typeLabel),
                    if (place.area.isNotEmpty) _Meta(Icons.location_on, place.area, accent: true),
                  ]),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if (place.hours.isNotEmpty)
                      _OpenPill(place)
                    else if (open != null && open.trim().isNotEmpty)
                      _GlassPill(child: Text(trf('مفتوح لحد {0}', [open]), style: Txt.footnote)),
                    if (place.price.isNotEmpty || place.pricePerPerson != null)
                      _GlassPill(
                          child: Text.rich(TextSpan(children: [
                        if (place.price.isNotEmpty)
                          TextSpan(
                              text: place.price,
                              style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.label)),
                        if (place.price.isNotEmpty && place.pricePerPerson != null) const TextSpan(text: '   '),
                        if (place.pricePerPerson != null) TextSpan(text: spendLabel(place.pricePerPerson!)),
                      ]), style: Txt.footnote)),
                  ]),
                  if (place.tags.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(place.tags.join(tr('، ')), style: Txt.secondary),
                  ],
                  if (rank > 0 && total > 1) ...[
                    const SizedBox(height: 4),
                    Text(trf('#{0} من {1} {2} ببغداد', [rank, total, plural]), style: Txt.footnote),
                  ],
                  const SizedBox(height: 16),
                  Row(children: [
                    for (final (i, a) in [
                      _Action(
                          icon: directionsIcon,
                          primary: true,
                          label: tr('الاتجاهات'),
                          onTap: () {
                            repoOf(context).logEvent(place.id, 'directions');
                            openDirections(context, place);
                          }),
                      _Action(
                          icon: Icons.phone_outlined,
                          label: tr('اتصال'),
                          onTap: phone == null || phone.isEmpty
                              ? null
                              : () {
                                  repoOf(context).logEvent(place.id, 'call');
                                  _open(Uri(scheme: 'tel', path: phone));
                                }),
                      _Action(
                          icon: fav ? Icons.bookmark : Icons.bookmark_border,
                          label: fav ? (isEn ? 'Saved' : 'محفوظ') : (isEn ? 'Save' : 'حفظ'),
                          onTap: () => _save(place)),
                      whatsapp != null && whatsapp.isNotEmpty
                          ? _Action(
                              icon: AppIcons.chat_bubble_text_fill,
                              label: tr('واتساب'),
                              onTap: () {
                                repoOf(context).logEvent(place.id, 'whatsapp');
                                _open(Uri.parse(
                                    'https://wa.me/$whatsapp?text=${Uri.encodeComponent(isEn ? 'Hello, I found ${place.name} on Outly and have a question' : 'مرحبا، شفت ${place.name} على تطبيق Outly وأريد أستفسر')}'));
                              })
                          : _Action(
                              icon: Icons.ios_share,
                              label: isEn ? 'Share' : 'مشاركة',
                              onTap: () => _share(place)),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: a),
                    ]
                  ]),
                  const SizedBox(height: 14),
                  Container(
                      decoration: glassBox(radius: 26),
                      padding: const EdgeInsets.all(4),
                      child: Row(children: [
                        // The menu is the second tab on screen; its index stays last.
                        for (final (index, t) in [
                          (0, isEn ? 'Overview' : 'نبذة'),
                          (3, tr('المنيو')),
                          (1, isEn ? 'Reviews' : 'التقييمات'),
                          (2, isEn ? 'Photos' : 'الصور')
                        ])
                          Expanded(
                              child: Semantics(
                                  selected: index == _tab,
                                  child: InkWell(
                                      borderRadius: BorderRadius.circular(22),
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        if (index == 3) repoOf(context).logEvent(place.id, 'menu');
                                        _selectTab(index);
                                      },
                                      child: AnimatedContainer(
                                          duration: reduced ? Duration.zero : const Duration(milliseconds: 180),
                                          alignment: Alignment.center,
                                          height: 42,
                                          padding: const EdgeInsets.symmetric(horizontal: 4),
                                          decoration: index == _tab
                                              ? glassBox(radius: 22, color: AppColors.accent, lifted: false)
                                              : null,
                                          child: FittedBox(
                                              child: Text(t,
                                                  style: TextStyle(
                                                      fontSize: 14.5,
                                                      fontWeight: FontWeight.w600,
                                                      color: index == _tab ? Colors.white : AppColors.label)))))))
                      ])),
                ],
                if (_tab == 2) ...[
                  if (place.photos.isEmpty)
                    EmptyNote(isEn ? 'No photos yet' : 'ماكو صور بعد', icon: Icons.photo_outlined),
                  for (final url in place.photos)
                    Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: PlaceImage(url: url, fallback: place.color, height: 220, radius: 22))
                ],
                if (_tab == 3) _menuTab(place, editing),
                if (_tab == 0) ...[
                  for (final o in offers) ...[
                    const SizedBox(height: 16),
                    _OfferStrip(offer: o),
                    if (editing)
                      Wrap(spacing: 8, children: [
                        EditPill(isEn ? 'Edit offer' : 'عدّل العرض', () => editOffer(context, place, o)),
                        EditPill(tr('وقّف العرض'), () => stopOffer(context, o),
                            icon: AppIcons.trash, danger: true),
                      ]),
                  ],
                  if (editing) ...[
                    const SizedBox(height: 12),
                    Wrap(spacing: 8, children: [
                      EditPill(tr('عرض جديد'), () => editOffer(context, place), icon: AppIcons.plus),
                      EditPill(tr('فعالية جديدة'), () => editEvent(context, place), icon: AppIcons.plus),
                    ]),
                  ],
                  if (place.amenities.isNotEmpty) ...[
                    _Heading(isEn ? 'Amenities' : tr('الخدمات')),
                    LayoutBuilder(
                        builder: (context, box) => SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            child: Row(children: [
                              for (final (i, a) in place.amenities.indexed)
                                Container(
                                    width: ((box.maxWidth - 32) / 5).clamp(68.0, 110.0),
                                    height: 84,
                                    margin: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 8),
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                    decoration: glassBox(radius: 18, color: AppColors.glassTile, lifted: false),
                                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                      Icon(a.icon, size: 24),
                                      const SizedBox(height: 6),
                                      Flexible(
                                          child: Text(
                                              a == Amenity.wifi && place.wifiMbps != null
                                                  ? '${a.label} ${place.wifiMbps} Mbps'
                                                  : a.label,
                                              textAlign: TextAlign.center,
                                              style: Txt.caption.copyWith(color: AppColors.label, height: 1.15),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis))
                                    ]))
                            ]))),
                  ],
                  if (place.hours.isNotEmpty) ...[
                    _Heading(tr('أوقات الدوام'), trailing: _OpenPill(place)),
                    Container(
                        decoration: glassBox(),
                        clipBehavior: Clip.antiAlias,
                        child: Material(
                            type: MaterialType.transparency,
                            child: ExpansionTile(
                                shape: const Border(),
                                collapsedShape: const Border(),
                                leading: const Icon(Icons.schedule),
                                title: Row(children: [
                                  Text(tr('اليوم'), style: Txt.callout),
                                  const SizedBox(width: 8),
                                  Expanded(
                                      child: Text(
                                          _hours(
                                              place, DateTime.now().toUtc().add(const Duration(hours: 3)).weekday),
                                          textAlign: TextAlign.end,
                                          style: Txt.callout,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis)),
                                ]),
                                children: [
                                  for (int d = 1; d <= 7; d++)
                                    ListTile(
                                        dense: true,
                                        title: Text(weekdayName(DateTime(2024, 1, d)), style: Txt.subhead),
                                        trailing: Text(_hours(place, d), style: Txt.subhead))
                                ])))
                  ],
                  if (events.isNotEmpty) ...[
                    _Heading(tr('فعاليات جاية')),
                    for (final e in events) ...[
                      Padding(padding: const EdgeInsets.only(bottom: 10), child: EventCard(event: e)),
                      if (editing)
                        Wrap(spacing: 8, children: [
                          EditPill(isEn ? 'Edit event' : 'عدّل الفعالية', () => editEvent(context, place, e)),
                          EditPill(tr('احذف الفعالية'), () => removeEvent(context, e),
                              icon: AppIcons.trash, danger: true),
                        ]),
                    ],
                  ],
                  if (place.moods.isNotEmpty) ...[
                    _Heading(tr('عن المكان')),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final m in place.moods)
                        _GlassPill(
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(AppIcons.person_2_fill, size: 15, color: AppColors.accentInk),
                          const SizedBox(width: 6),
                          Text(trf('يناسب {0}', [(m.audience)]), style: const TextStyle(fontSize: 14)),
                        ])),
                    ]),
                  ],
                  _Heading(tr('الموقع')),
                  Container(
                      decoration: glassBox(),
                      clipBehavior: Clip.antiAlias,
                      child: Column(children: [
                        Tappable(
                          label: trf('افتح {0} بالخرائط', [(place.name)]),
                          onTap: () => openDirections(context, place),
                          child: MiniMap(places: [place], focus: place, height: 170, zoom: 15),
                        ),
                        Padding(
                            padding: const EdgeInsetsDirectional.only(start: 14, end: 6),
                            child: Row(children: [
                              Icon(AppIcons.location_fill, size: 16, color: AppColors.accentInk),
                              const SizedBox(width: 6),
                              Expanded(child: Text(trf('{0}، بغداد', [(place.area)]), style: Txt.secondary)),
                              TextButton(
                                  onPressed: () => openDirections(context, place),
                                  child: Text(tr('الاتجاهات'))),
                            ])),
                      ])),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                      onPressed: () => _selectTab(1),
                      icon: const Icon(Icons.star_outline_rounded),
                      label: Text(isEn ? 'Reviews & Ratings' : 'التقييمات والآراء')),
                ],
                if (_tab == 1) _reviewsTab(place),
              ])),
            ),
          ),
          // The floating bottom bar covers this much of the page.
          SliverToBoxAdapter(
              child: Builder(builder: (c) => SizedBox(height: 28 + MediaQuery.paddingOf(c).bottom))),
        ],
      ),
      bottomNavigationBar: _FrostedFooter(
          child: _tab == 1
              ? FilledButton.icon(
                  onPressed: () => _writeReview(place),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(tr('اكتب تقييم')))
              : _BookBar(place: place)),
    );
  }

  Future<void> _save(Place place) async {
    if (!await requireSignIn(context) || !mounted) return;
    HapticFeedback.lightImpact();
    try {
      await context.read<AppState>().toggleFavorite(place.id);
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  void _reloadMenu() => setState(() => _menu = repoOf(context).menu(widget.placeId));

  Widget _menuTab(Place place, bool editing) => FutureBuilder<List<MenuItem>>(
      future: _menu,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(padding: EdgeInsets.all(28), child: CupertinoActivityIndicator());
        }
        final items = (snap.data ?? const <MenuItem>[]).where((i) => i.available).toList();
        final add = Align(
            alignment: AlignmentDirectional.centerStart,
            child: EditPill(tr('أكلة جديدة'), () async {
              if (await editMenuItem(context, place, items) && mounted) _reloadMenu();
            }, icon: AppIcons.plus));
        if (items.isEmpty) {
          return Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                EmptyNote(isEn ? 'This place hasn’t posted a menu yet.' : 'المكان ما نزّل المنيو بعد.',
                    icon: Icons.restaurant_menu_rounded),
                if (editing) add,
              ]));
        }
        final groups = <String, List<MenuItem>>{};
        for (final i in items) {
          (groups[i.section] ??= []).add(i);
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (editing) ...[const SizedBox(height: 10), add],
          if (items.length > 8) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
                onPressed: () => showMenuSheet(context, place, items),
                icon: const Icon(Icons.search),
                label: Text(isEn ? 'Search the menu' : 'دَوّر بالمنيو')),
          ],
          for (final g in groups.entries) ...[
            _Heading(g.key),
            Container(
                decoration: glassBox(),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(children: [
                  for (final i in g.value)
                    MenuRow(
                        item: i,
                        onEdit: !editing
                            ? null
                            : () async {
                                if (await editMenuItem(context, place, items, i) && mounted) _reloadMenu();
                              },
                        onDelete: !editing
                            ? null
                            : () async {
                                if (await removeMenuItem(context, i) && mounted) _reloadMenu();
                              })
                ])),
          ],
          const SizedBox(height: 12),
          Text(
              isEn
                  ? 'Prices are provided by the venue and may change.'
                  : 'الأسعار من المكان وممكن تتغير.',
              style: Txt.footnote,
              textAlign: TextAlign.center),
        ]);
      });

  Future<void> _deleteReview(Review r) async {
    if (!await confirmDestructive(context,
        title: isEn ? 'Delete ${r.authorName}’s review?' : 'تمسح تقييم ${r.authorName}؟',
        message: isEn ? 'It cannot be brought back.' : 'ما يرجع بعدين.',
        action: isEn ? 'Delete' : 'امسحه')) return;
    if (!mounted) return;
    try {
      await repoOf(context).adminDeleteReview(r.id);
      if (!mounted) return;
      reloadReviews();
      await context.read<AppState>().refreshPlaces();
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  Future<void> _pickStars() async {
    final picked = await showAppSheet<int>(context,
        title: isEn ? 'Filter by rating' : 'صفّي حسب التقييم',
        builder: (ctx) => Column(children: [
              for (final n in [0, 5, 4, 3, 2, 1])
                ListTile(
                    title: n == 0
                        ? Text(isEn ? 'All' : 'الكل')
                        : Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Stars(value: n.toDouble(), size: 18)),
                    trailing: (_stars ?? 0) == n ? Icon(Icons.check, color: AppColors.accentInk) : null,
                    onTap: () => Navigator.pop(ctx, n))
            ]));
    if (picked != null && mounted) setState(() => _stars = picked == 0 ? null : picked);
  }

  Widget _reviewsTab(Place place) => FutureBuilder<List<Review>>(
      future: _reviews,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator());
        }
        if (snap.hasError) {
          return ErrorRetry(
              message: friendlyError(snap.error!),
              onRetry: () => setState(() => _reviews = _loadReviews()));
        }
        final list = snap.data ?? const <Review>[];
        final summary = Container(
            decoration: glassBox(radius: 22),
            padding: const EdgeInsets.all(16),
            child: _ReviewsSummary(
                place: place,
                reviews: list,
                stars: _stars,
                onStars: (n) => setState(() => _stars = _stars == n ? null : n)));
        if (list.isEmpty) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            summary,
            _Highlights(place: place),
            const SizedBox(height: 14),
            if (place.reviewCount > 0) Text(tr('ماكو تقييمات بالتطبيق بعد. كون أول واحد!'), style: Txt.secondary),
          ]);
        }
        final tagCounts = <String, int>{};
        for (final r in list) {
          for (final t in {...r.liked, ...r.disliked}) {
            tagCounts[t] = (tagCounts[t] ?? 0) + 1;
          }
        }
        final withPhotos = list.where((r) => r.photoPath != null).length;
        final filtered = list
            .where((r) =>
                (!_photosOnly || r.photoPath != null) &&
                (_stars == null || r.rating == _stars) &&
                (_tag == null || r.liked.contains(_tag) || r.disliked.contains(_tag)))
            .toList();
        if (_highest) filtered.sort((a, b) => b.rating.compareTo(a.rating));
        final shown = _showAll ? filtered : filtered.take(3).toList();
        final photos = list.map((r) => r.photoPath).whereType<String>().toList();
        final all = !_photosOnly && _stars == null && _tag == null;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          summary,
          _Highlights(place: place),
          const SizedBox(height: 12),
          SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(spacing: 8, children: [
                PillChip(
                    label: '${isEn ? 'All Reviews' : 'الكل'} (${list.length})',
                    active: all,
                    onTap: () => setState(() {
                          _photosOnly = false;
                          _stars = null;
                          _tag = null;
                        })),
                if (withPhotos > 0)
                  PillChip(
                      label: '${isEn ? 'With Photos' : 'ويا صور'} ($withPhotos)',
                      active: _photosOnly,
                      onTap: () => setState(() => _photosOnly = !_photosOnly)),
                for (final t in topTags(tagCounts, 4))
                  PillChip(
                      label: '${tr(t)} (${tagCounts[t]})',
                      active: _tag == t,
                      onTap: () => setState(() => _tag = _tag == t ? null : t)),
              ])),
          const SizedBox(height: 4),
          Wrap(alignment: WrapAlignment.spaceBetween, spacing: 8, children: [
            PillChip(
                icon: Icons.filter_alt_outlined,
                label: _stars == null ? (isEn ? 'Filter' : 'تصفية') : '$_stars ★',
                active: _stars != null,
                onTap: _pickStars),
            PillChip(
                icon: Icons.swap_vert,
                label: _highest
                    ? (isEn ? 'Sort: Highest' : 'الترتيب: الأعلى')
                    : (isEn ? 'Sort: Most Recent' : 'الترتيب: الأحدث'),
                active: false,
                onTap: () => setState(() => _highest = !_highest)),
          ]),
          if (photos.isNotEmpty) ...[
            _Heading('${isEn ? 'User Photos' : 'صور الزوّار'} (${photos.length})',
                trailing: _photosOnly
                    ? null
                    : TextButton(
                        onPressed: () => setState(() => _photosOnly = true),
                        child: Text(isEn ? 'See All →' : 'شوف الكل ←'))),
            SizedBox(
                height: 86,
                child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: photos.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => PlaceImage(
                        url: repoOf(context).mediaUrl(photos[i]),
                        fallback: place.color,
                        width: 86,
                        height: 86,
                        radius: 18))),
          ],
          _Heading('${isEn ? "Reviews" : "التقييمات"} (${filtered.length})'),
          if (filtered.isEmpty)
            Text(isEn ? 'No reviews match this filter.' : 'ماكو تقييمات بهالتصفية.', style: Txt.secondary),
          for (final r in shown) ...[
            _ReviewTile(review: r),
            if (context.read<AppState>().editing)
              Wrap(spacing: 8, children: [
                EditPill(isEn ? 'Reply as the venue' : 'رد باسم المكان', () async {
                  if (await replyTo(context, r) && mounted) reloadReviews();
                }),
                EditPill(isEn ? 'Delete review' : 'امسح التقييم', () => _deleteReview(r),
                    icon: AppIcons.trash, danger: true),
              ]),
          ],
          if (filtered.length > 3)
            Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                    onPressed: () => setState(() => _showAll = !_showAll),
                    child: Text(_showAll ? tr('اعرض أقل') : trf('كل التقييمات ({0})', [(filtered.length)])))),
          const SafetyLinks(),
        ]);
      });
}

/// The round glass back button beside a page's title.
class _BackCircle extends StatelessWidget {
  const _BackCircle({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: onTap,
      style: IconButton.styleFrom(
          minimumSize: const Size.square(44),
          backgroundColor: AppColors.glass,
          side: BorderSide(color: AppColors.glassLine)),
      icon: const Icon(Icons.arrow_back, size: 21));
}

/// Smoked-glass round button over a photo, the pair of [HeartButton].
class _PhotoButton extends StatelessWidget {
  const _PhotoButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tappable(
      label: label,
      onTap: onTap,
      child: SizedBox.square(
          dimension: 48,
          child: Center(
              child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: const Color(0x6B0B1120),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0x8CFFFFFF))),
                  child: Icon(icon, size: 19, color: Colors.white)))));
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text, {this.accent = false});
  final IconData icon;
  final String text;
  final bool accent;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 1, height: 16, color: AppColors.chevron),
        const SizedBox(width: 10),
        Icon(icon, size: 17, color: accent ? AppColors.accentInk : AppColors.label),
        const SizedBox(width: 5),
        Flexible(child: Text(text, style: Txt.footnote.copyWith(fontSize: 14))),
      ]);
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
      decoration: glassBox(radius: 20, color: AppColors.glassTile, lifted: false),
      child: child);
}

/// "Open now" in the brand lime; closed and closing soon keep their own colours.
class _OpenPill extends StatelessWidget {
  const _OpenPill(this.place);
  final Place place;

  @override
  Widget build(BuildContext context) {
    final open = openStatus(place.hours, baghdadNow()).isOpen;
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
        decoration: glassBox(
            radius: 20,
            color: !open
                ? AppColors.glassTile
                : AppColors.isDark
                    ? const Color(0xffe4f58a)
                    : AppColors.accentTint,
            lifted: false),
        child: OpenStatusText(place, color: open && AppColors.isDark ? const Color(0xff111a10) : null));
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Row(children: [
        Expanded(child: Text(text, style: Txt.title3)),
        if (trailing != null) trailing!,
      ]));
}

/// The bar at the foot of the page: content blurs as it passes beneath.
class _FrostedFooter extends StatelessWidget {
  const _FrostedFooter({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final opaque = MediaQuery.highContrastOf(context);
    final bar = DecoratedBox(
        decoration: BoxDecoration(
            color: AppColors.bg.withValues(alpha: opaque ? 1 : .55),
            border: Border(top: BorderSide(color: AppColors.glassLine))),
        child: SafeArea(
            top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), child: child)));
    return opaque
        ? bar
        : ClipRect(child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20), child: bar));
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.place, this.dots = true});
  final Place place;
  final bool dots;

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
          Stack(fit: StackFit.expand, children: [
            PlaceImage(url: null, fallback: widget.place.color),
            Center(child: Icon(widget.place.category.icon, size: 58, color: AppColors.accentInk))
          ])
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
                stops: [0, .3, .55, 1],
                colors: [Color(0x47000000), Color(0x00000000), Color(0x00000000), Color(0x8A000000)],
              ),
            ),
          ),
        ),
        if (widget.dots && photos.length > 1)
          PositionedDirectional(
            end: 14,
            bottom: 14,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration:
                    BoxDecoration(color: const Color(0x99000000), borderRadius: BorderRadius.circular(12)),
                child: photos.length > 7
                    ? Text('${_page + 1} / ${photos.length}',
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.white))
                    : Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
                        for (var i = 0; i < photos.length; i++)
                          AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: i == _page ? 13 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                  color: i == _page ? Colors.white : Colors.white54,
                                  borderRadius: BorderRadius.circular(4)))
                      ]),
              ),
            ),
          ),
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap, this.primary = false});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final ink = primary ? AppColors.onAccent : AppColors.label;
    return Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Tappable(
            label: label,
            onTap: onTap,
            child: Container(
                height: 70,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: glassBox(
                    radius: 18, color: primary ? AppColors.accent : AppColors.glassTile, lifted: primary),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, size: 23, color: ink),
                  const SizedBox(height: 5),
                  FittedBox(
                      child:
                          Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: ink)))
                ]))));
  }
}

/// The big score beside the share of each star; a bar filters the list below.
class _ReviewsSummary extends StatelessWidget {
  const _ReviewsSummary(
      {required this.place, required this.reviews, required this.stars, required this.onStars});
  final Place place;
  final List<Review> reviews;
  final int? stars;
  final ValueChanged<int> onStars;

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
    final score = Semantics(
        label: trf('التقييم {0} من 5، {1} تقييم',
            [(place.rating.toStringAsFixed(1)), (formatCount(place.reviewCount))]),
        excludeSemantics: true,
        child: Column(children: [
          Text(place.rating.toStringAsFixed(1),
              style: Txt.largeTitle.copyWith(fontSize: 48, height: 1.1, color: AppColors.accentInk)),
          Stars(value: place.rating, size: 19),
          const SizedBox(height: 4),
          Text('(${trf('{0} تقييم', [(formatCount(place.reviewCount))])})', style: Txt.caption),
        ]));
    if (reviews.isEmpty) return Center(child: score);
    return Row(children: [
      score,
      Container(
          width: 1,
          height: 92,
          margin: const EdgeInsets.symmetric(horizontal: 14),
          color: AppColors.separator),
      Expanded(
          child: Column(children: [
        for (int n = 5; n > 0; n--)
          Builder(builder: (_) {
            final ratio = reviews.where((r) => r.rating == n).length / reviews.length;
            return Tappable(
                label: '${trf('{0} من 5', [n])}، ${(ratio * 100).round()}%',
                selected: stars == n,
                onTap: () => onStars(n),
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      SizedBox(
                          width: 12,
                          child: Text('$n',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                      Icon(Icons.star_rounded, size: 15, color: AppColors.star),
                      const SizedBox(width: 6),
                      Expanded(
                          child: LinearProgressIndicator(
                              value: ratio,
                              color: stars == n ? AppColors.accentInk : const Color(0xffb1ce00),
                              backgroundColor: AppColors.fillStrong,
                              borderRadius: BorderRadius.circular(8),
                              minHeight: 8)),
                      SizedBox(
                          width: 40,
                          child:
                              Text('${(ratio * 100).round()}%', textAlign: TextAlign.end, style: Txt.caption))
                    ])));
          })
      ]))
    ]);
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
              Avatar(name: review.authorName, size: 44),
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
              const SizedBox(width: 6),
              Semantics(
                  label: trf('{0} من 5', [(review.rating)]),
                  excludeSemantics: true,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('${review.rating}', style: Txt.headline),
                    Icon(Icons.star_rounded, size: 19, color: AppColors.star)
                  ])),
              SafetyMenu(review),
            ],
          ),
          const SizedBox(height: 8),
          Text(review.body, style: Txt.callout),
          if (review.liked.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(trf('عجبه: {0}', [(review.liked.map(tr).join(tr('، ')))]),
                  style: TextStyle(fontSize: 13, color: AppColors.accentInk)),
            ),
          if (review.disliked.isNotEmpty)
            Text(trf('ما عجبه: {0}', [(review.disliked.map(tr).join(tr('، ')))]),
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
              decoration: glassBox(radius: 14, color: AppColors.glassTile, lifted: false),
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
        decoration: glassBox(color: AppColors.accentTint),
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
              decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(17)),
              child: Text(tr('خذ الكود'),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.onAccent)),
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
      decoration: glassBox(radius: 22),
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
                  TextSpan(text: good.map(tr).join(tr('، '))),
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
                  TextSpan(text: bad.map(tr).join(tr('، '))),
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
    return Row(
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
                child: FilledButton.icon(
                  icon: const Icon(Icons.calendar_month_outlined),
                  onPressed: () async {
                    final ok = await showBookingSheet(context, place);
                    if (ok == true && context.mounted)
                      toast(context, tr('انرسل طلب الحجز. تابعه من حسابي ← حجوزاتي'));
                  },
                  label: Text('${bookingTitle(place)} · ${isEn ? 'free' : 'ببلاش'}',
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
    );
  }
}
