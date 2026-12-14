import 'package:flutter/material.dart';
import 'package:yalla_netla3/widgets/outly.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_map.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

enum _Filter { all, saved, restaurant, cafe, entertainment }

extension on _Filter {
  String get label => switch (this) {
        _Filter.all => tr('الكل'),
        _Filter.saved => tr('محفوظاتي'),
        _Filter.restaurant => PlaceCategory.restaurant.label,
        _Filter.cafe => PlaceCategory.cafe.label,
        _Filter.entertainment => PlaceCategory.entertainment.label,
      };

  IconData? get icon => switch (this) {
        _Filter.all => null,
        _Filter.saved => AppIcons.heart,
        _Filter.restaurant => PlaceCategory.restaurant.icon,
        _Filter.cafe => PlaceCategory.cafe.icon,
        _Filter.entertainment => PlaceCategory.entertainment.icon,
      };
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const _cardsHeight = 160.0;
  static const _bottomGap = 12.0;

  final _map = MapController();
  final _pages = PageController(viewportFraction: 0.99);
  _Filter _filter = _Filter.all;
  String? _selectedId;
  LatLng? _me;
  String _query = '';
  bool _locating = false;
  bool _ready = false;
  String? _fittedKey;
  int? _animatingTo;

  /// Height of the tab bar (plus the home indicator) the map extends under.
  double _inset = 0;

  @override
  void dispose() {
    _pages.dispose();
    _map.dispose();
    super.dispose();
  }

  List<Place> _visible(AppState app) {
    final all = app.places
        .where((p) => p.hasLocation && [p.name, p.area, p.typeLabel, ...p.tags].join(' ').toLowerCase().contains(_query));
    return switch (_filter) {
      _Filter.all => all.toList(),
      _Filter.saved => all.where((p) => app.favorites.contains(p.id)).toList(),
      _Filter.restaurant => all.where((p) => p.category == PlaceCategory.restaurant).toList(),
      _Filter.cafe => all.where((p) => p.category == PlaceCategory.cafe).toList(),
      _Filter.entertainment => all.where((p) => p.category == PlaceCategory.entertainment).toList(),
    };
  }

  /// Frame every visible pin, leaving room for the chips and the cards.
  void _fit(List<Place> places) {
    if (!_ready || places.isEmpty) return;
    final pts = places.map((p) => latLngOf(p)!).toList();
    if (pts.length == 1) {
      _map.move(pts.first, 15);
    } else {
      _map.fitCamera(CameraFit.coordinates(
        coordinates: pts,
        padding: EdgeInsets.fromLTRB(44, 34, 44, _cardsHeight + 36 + _inset),
        maxZoom: 15,
      ));
    }
  }

  void _select(Place p, List<Place> visible, {bool fromCards = false}) {
    if (p.id != _selectedId) HapticFeedback.selectionClick();
    setState(() => _selectedId = p.id);
    final ll = latLngOf(p);
    if (ll != null && _ready) {
      final z = _map.camera.zoom;
      _map.move(ll, z < 13.5 ? 13.5 : z);
    }
    if (!fromCards) {
      final i = visible.indexWhere((x) => x.id == p.id);
      if (i >= 0 && _pages.hasClients) {
        // Ignore the page changes the animation passes through on its way.
        _animatingTo = i;
        _pages
            .animateToPage(i, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic)
            .whenComplete(() => _animatingTo = null);
      }
    }
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) toast(context, tr('شغّل خدمة الموقع من إعدادات التلفون'));
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        if (mounted) toast(context, tr('اسمح لـ«وين نطلع» يوصل لموقعك من الإعدادات'));
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)),
      );
      if (!mounted) return;
      final me = LatLng(pos.latitude, pos.longitude);
      setState(() => _me = me);
      _map.move(me, 14);
    } catch (_) {
      if (mounted) toast(context, tr('ما گدرنا نلگى موقعك هسة'));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final visible = _visible(app);
    Place? selected;
    for (final p in visible) {
      if (p.id == _selectedId) selected = p;
    }
    selected ??= visible.isEmpty ? null : visible.first;

    // Re-frame when the filter changes or the places arrive.
    final key = '$_query:${_filter.name}:${visible.length}';
    if (_ready && _fittedKey != key) {
      _fittedKey = key;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fit(visible);
      });
    }
    final me = _me;
    _inset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Column(children: [
        SafeArea(
            bottom: false,
            child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const OutlyHeader(),
                  if (MediaQuery.sizeOf(context).height > 680 && MediaQuery.viewInsetsOf(context).bottom == 0)
                    OutlyTitle(
                        isEn ? 'Map Discovery' : 'اكتشف الخريطة',
                        isEn
                            ? 'Find restaurants, cafés and activities in Baghdad.'
                            : 'اكتشف المطاعم والكافيهات وأماكن الترفيه ببغداد.'),
                  Container(
                      decoration: panel(radius: 28),
                      child: TextField(
                          onTapOutside: (_) => FocusScope.of(context).unfocus(),
                          onChanged: (v) => setState(() {
                                _query = v.trim().toLowerCase();
                                _selectedId = null;
                              }),
                          style: Txt.subhead,
                          decoration: InputDecoration(
                              isDense: true,
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              prefixIcon: const Icon(Icons.search),
                              hintText: isEn ? 'Search venues, cuisine, area…' : 'ابحث عن مكان أو منطقة…',
                              suffixIcon: Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                                    Icon(Icons.location_on, size: 17, color: AppColors.accentInk),
                                    Text(isEn ? 'Baghdad' : 'بغداد', style: Txt.footnote)
                                  ]))))),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        for (final f in [
                          _Filter.restaurant,
                          _Filter.cafe,
                          _Filter.entertainment,
                          _Filter.saved,
                          _Filter.all
                        ])
                          Padding(
                              padding: const EdgeInsetsDirectional.only(end: 6),
                              child: InkWell(
                                  onTap: () => setState(() {
                                        _filter = f;
                                        _selectedId = null;
                                      }),
                                  child: Container(
                                      constraints: const BoxConstraints(minWidth: 58),
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                          color: _filter == f ? AppColors.accent : AppColors.fill,
                                          borderRadius: BorderRadius.circular(14)),
                                      child: Column(children: [
                                        Icon(f.icon ?? Icons.grid_view_rounded,
                                            color: _filter == f ? Colors.white : AppColors.label),
                                        Text(f.label,
                                            style:
                                                Txt.caption.copyWith(color: _filter == f ? Colors.white : AppColors.label))
                                      ]))))
                      ]))
                ]))),
        Expanded(
            child: Stack(
          children: [
            FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: baghdad,
                initialZoom: 12,
                minZoom: 9,
                maxZoom: 18,
                backgroundColor: AppColors.grouped,
                interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                onMapReady: () {
                  _ready = true;
                  _fittedKey = key;
                  _fit(visible);
                },
              ),
              children: [
                baseTiles(),
                if (me != null)
                  MarkerLayer(markers: [
                    Marker(point: me, width: 40, height: 40, child: const Center(child: MeDot())),
                  ]),
                MarkerLayer(markers: [
                  // Selected pin last, so it sits on top of nearby pins.
                  for (final p in [
                    ...visible.where((p) => p.id != selected?.id),
                    ...visible.where((p) => p.id == selected?.id)
                  ])
                    Marker(
                      point: latLngOf(p)!,
                      width: 56,
                      height: 56,
                      child: Semantics(
                        button: true,
                        label: p.name,
                        selected: p.id == selected?.id,
                        child: GestureDetector(
                          onTap: () => _select(p, visible),
                          child: Center(child: PlacePin(place: p, selected: p.id == selected?.id)),
                        ),
                      ),
                    ),
                ]),
              ],
            ),

            // Map buttons.
            PositionedDirectional(
              end: 8,
              bottom: _cardsHeight + _bottomGap + 14 + _inset,
              child: Column(
                children: [
                  RoundIconButton(
                    icon: AppIcons.location_fill,
                    symbol: 'location.fill',
                    label: tr('موقعي'),
                    color: _locating ? AppColors.secondary : AppColors.me,
                    onTap: _locating ? null : _locate,
                  ),
                  RoundIconButton(
                    icon: AppIcons.scope,
                    symbol: 'scope',
                    label: tr('اعرض كل الأماكن'),
                    onTap: () => _fit(visible),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: _cardsHeight + _bottomGap + 2 + _inset,
              child: const OsmAttribution(alignment: AlignmentDirectional.bottomStart),
            ),

            // Place cards, synced with the pins.
            if (visible.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: _bottomGap + _inset,
                height: _cardsHeight,
                child: PageView.builder(
                  // A new filter starts again from the first card.
                  key: ValueKey((_filter, _query)),
                  controller: _pages,
                  itemCount: visible.length,
                  onPageChanged: (i) {
                    if (_animatingTo == null) _select(visible[i], visible, fromCards: true);
                  },
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: _MapCard(place: visible[i]),
                  ),
                ),
              )
            else
              Positioned(
                left: 16,
                right: 16,
                bottom: _bottomGap + _inset,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 16, offset: Offset(0, 4))],
                  ),
                  child: Text(
                    app.placesLoading
                        ? tr('جاري تحميل الأماكن…')
                        : _filter == _Filter.saved
                            ? (app.signedIn
                                ? tr('ما حافظت أي مكان بعد. دوس القلب على أي مكان حتى يطلع هنا.')
                                : tr('سجّل دخول حتى تحفظ أماكنك.'))
                            : tr('ماكو أماكن بهالقسم بعد.'),
                    style: Txt.secondary,
                  ),
                ),
              ),
          ],
        ))
      ]),
    );
  }
}

class _MapCard extends StatelessWidget {
  const _MapCard({required this.place});
  final Place place;

  @override
  Widget build(BuildContext context) {
    final photos = place.photos;
    return Tappable(
      label: trf('{0}، {1}، {2}', [(place.name), (place.typeLabel), (place.area)]),
      onTap: () => context.push('/place/${place.id}'),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 16, offset: Offset(0, 4))],
        ),
        child: Row(
          children: [
            Stack(children: [
              PlaceImage(
                  url: photos.isEmpty ? null : photos.first,
                  fallback: place.color,
                  width: MediaQuery.sizeOf(context).width * .34,
                  height: 140,
                  radius: 16),
              PositionedDirectional(top: 4, end: 4, child: HeartButton(place: place, glass: true))
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(place.name, style: Txt.title3, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  FittedBox(fit: BoxFit.scaleDown, child: RatingRow(value: place.rating, count: place.reviewCount)),
                  const SizedBox(height: 2),
                  Text(
                    '${place.typeLabel} · ${place.area} · ${place.price}',
                    style: Txt.footnote,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Tappable(
                        label: trf('الاتجاهات إلى {0}', [(place.name)]),
                        onTap: () => openDirections(context, place),
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(16)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(directionsIcon, color: Colors.white, size: 15),
                              SizedBox(width: 5),
                              Text(tr('الاتجاهات'),
                                  style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      )),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
