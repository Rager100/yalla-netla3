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
import 'package:yalla_netla3/widgets/discovery.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_map.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _map = MapController();
  final _pages = PageController(keepPage: false);
  final _search = TextEditingController();
  VenueFilter _filter = VenueFilter.all;
  String? _area;
  bool _savedOnly = false;
  bool _expandedMap = false;
  bool _focusPin = false;
  double _drag = 0;
  bool _locating = false;
  bool _ready = false;
  LatLng? _me;
  String? _selectedId;
  String? _resultsKey;

  @override
  void dispose() {
    _search.dispose();
    _pages.dispose();
    _map.dispose();
    super.dispose();
  }

  List<Place> _visible(AppState app) {
    final query = _search.text.trim().toLowerCase();
    return app.places
        .where((p) =>
            p.hasLocation &&
            (_area == null || p.area == _area) &&
            (!_savedOnly || app.favorites.contains(p.id)) &&
            (_filter == VenueFilter.all || VenueFilter.of(p) == _filter) &&
            (query.isEmpty ||
                [p.name, p.area, p.typeLabel, ...p.tags].join(' ').toLowerCase().contains(query)))
        .toList();
  }

  void _fit(List<Place> places) {
    if (!_ready || places.isEmpty) return;
    final points = places.map((p) => latLngOf(p)!).toList();
    if (points.length == 1) {
      _map.move(points.first, 15);
      return;
    }
    final size = _map.camera.nonRotatedSize;
    if (size.height < 125 || size.width < 160) return;
    _map.fitCamera(CameraFit.coordinates(
        coordinates: points,
        padding: EdgeInsets.fromLTRB(44, size.height > 240 ? 75 : 55, 72, 42),
        maxZoom: 15));
  }

  void _select(Place p, List<Place> visible, {bool fromCards = false}) {
    FocusScope.of(context).unfocus();
    if (p.id != _selectedId) HapticFeedback.selectionClick();
    setState(() {
      _selectedId = p.id;
      if (!fromCards) {
        _expandedMap = false;
        _focusPin = true;
      }
    });
    if (_ready) {
      final zoom = _map.camera.zoom;
      _map.move(latLngOf(p)!, zoom < 13.5 ? 13.5 : zoom);
    }
    if (!fromCards) _syncPage(visible);
  }

  void _syncPage(List<Place> visible) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pages.hasClients) return;
      final index = visible.indexWhere((p) => p.id == _selectedId);
      if (index >= 0 && _pages.page?.round() != index) _pages.jumpToPage(index);
    });
  }

  void _resize(bool expanded) {
    FocusScope.of(context).unfocus();
    setState(() {
      _expandedMap = expanded;
      _focusPin = false;
    });
    if (!expanded) _syncPage(_visible(context.read<AppState>()));
  }

  Future<void> _pickArea(AppState app) async {
    FocusScope.of(context).unfocus();
    final areas = app.places
        .where((p) => p.hasLocation && p.area.isNotEmpty)
        .map((p) => p.area)
        .toSet()
        .toList()
      ..sort();
    await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              ListTile(
                  leading: const Icon(Icons.bookmark_border),
                  title: Text(isEn ? 'Saved places' : 'محفوظاتي'),
                  trailing: Switch(
                      value: _savedOnly,
                      onChanged: (value) {
                        setState(() => _savedOnly = value);
                        Navigator.pop(sheet);
                      }),
                  onTap: () {
                    setState(() => _savedOnly = !_savedOnly);
                    Navigator.pop(sheet);
                  }),
              const Divider(),
              for (final area in <String?>[null, ...areas])
                ListTile(
                    title: Text(area ?? (isEn ? 'All Baghdad' : 'كل بغداد')),
                    trailing: area == _area ? Icon(Icons.check, color: AppColors.accentInk) : null,
                    onTap: () {
                      setState(() => _area = area);
                      Navigator.pop(sheet);
                    })
            ])));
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
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)),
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
    final key = visible.map((p) => p.id).join('|');
    if (_resultsKey != key) {
      _resultsKey = key;
      _selectedId = visible.firstOrNull?.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _resultsKey == key) _fit(visible);
      });
    }
    final selected = visible.where((p) => p.id == _selectedId).firstOrNull;
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(body: SafeArea(child: LayoutBuilder(builder: (context, box) {
      final height = box.maxHeight;
      final compact = height < 420 || typing || MediaQuery.textScalerOf(context).scale(16) > 23;
      final cardHeight = height < 235 || _expandedMap
          ? 0.0
          : visible.isEmpty
              ? 76.0
              : compact
                  ? 88.0
                  : height < 530 && !_focusPin
                      ? 158.0
                      : (height * .39).clamp(198.0, 310.0);
      final city = _area ?? (isEn ? 'Baghdad' : 'بغداد');
      return Column(children: [
        if (!_expandedMap && !_focusPin)
          Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                    key: const ValueKey('mapSearch'),
                    height: 44,
                    decoration: panel(radius: 28),
                    child: Row(children: [
                      const SizedBox(width: 12),
                      const Icon(Icons.search, size: 21),
                      const SizedBox(width: 7),
                      Expanded(
                          child: TextField(
                              controller: _search,
                              onChanged: (_) => setState(() {}),
                              onTapOutside: (_) => FocusScope.of(context).unfocus(),
                              textInputAction: TextInputAction.search,
                              style: const TextStyle(fontSize: 14),
                              decoration: InputDecoration.collapsed(
                                  hintText:
                                      isEn ? 'Search venues, cuisine, area…' : 'دَوّر على مكان أو منطقة…',
                                  hintStyle: Txt.footnote))),
                      if (_search.text.isNotEmpty)
                        IconButton(
                            tooltip: isEn ? 'Clear' : 'مسح',
                            onPressed: () => setState(_search.clear),
                            icon: const Icon(Icons.close, size: 18)),
                      Container(width: 1, height: 19, color: AppColors.border),
                      TextButton(
                          onPressed: () => _pickArea(app),
                          style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              foregroundColor: AppColors.accentInk),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(_savedOnly ? Icons.bookmark : Icons.location_on, size: 17),
                            ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: box.maxWidth * .19),
                                child: Text(city,
                                    overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
                            const Icon(Icons.keyboard_arrow_down, size: 16)
                          ]))
                    ])),
                if (!compact) ...[
                  const SizedBox(height: 12),
                  VenueCategories(
                      active: _filter,
                      onSelected: (filter) {
                        FocusScope.of(context).unfocus();
                        setState(() => _filter = filter);
                      }),
                ],
              ])),
        Expanded(child: LayoutBuilder(builder: (context, canvas) {
          final sheetHeight = canvas.maxHeight - cardHeight < 125 ? 0.0 : cardHeight;
          return Stack(clipBehavior: Clip.hardEdge, children: [
            // The map camera is sized to the visible area, even on small phones.
            Positioned.fill(
                bottom: sheetHeight > 0 ? sheetHeight - 20 : 0,
                child: FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                      initialCenter: baghdad,
                      initialZoom: 12,
                      minZoom: 9,
                      maxZoom: 18,
                      backgroundColor: AppColors.grouped,
                      interactionOptions:
                          const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                      onMapReady: () {
                        _ready = true;
                        _fit(visible);
                      },
                      onTap: (_, __) => _resize(!_expandedMap)),
                  children: [
                    baseTiles(warm: true),
                    if (_me != null)
                      MarkerLayer(markers: [
                        Marker(point: _me!, width: 40, height: 40, child: const Center(child: MeDot()))
                      ]),
                    _DiscoveryPins(
                        places: visible,
                        selected: _expandedMap ? null : selected,
                        onSelect: (p) => _select(p, visible)),
                  ],
                )),
            if (canvas.maxHeight - sheetHeight >= 125)
              PositionedDirectional(
                  top: 8,
                  end: 10,
                  child: _MapButton(
                      icon: _expandedMap
                          ? Icons.fullscreen_exit
                          : _focusPin
                              ? Icons.tune
                              : Icons.fullscreen,
                      label: _expandedMap || _focusPin
                          ? (isEn ? 'Show filters' : 'إظهار الفلاتر')
                          : (isEn ? 'Expand map' : 'تكبير الخريطة'),
                      onTap: () => _resize(!_expandedMap && !_focusPin))),
            if (canvas.maxHeight - sheetHeight > 99)
              PositionedDirectional(
                  end: 10,
                  bottom: sheetHeight + 6,
                  child: Column(children: [
                    _MapButton(
                        icon: Icons.near_me_outlined,
                        label: isEn ? 'My location' : 'موقعي',
                        onTap: _locate,
                        busy: _locating),
                    const SizedBox(height: 6),
                    _MapButton(
                        icon: Icons.layers_outlined,
                        label: isEn ? 'Fit all results' : 'اعرض كل الأماكن',
                        onTap: () => _fit(visible))
                  ])),
            Positioned(
                left: 0,
                right: 0,
                bottom: sheetHeight,
                child: const OsmAttribution(alignment: AlignmentDirectional.bottomStart)),
            if (sheetHeight > 0)
              Positioned(
                  left: 5,
                  right: 5,
                  bottom: 6,
                  height: sheetHeight - 6,
                  child: Container(
                    decoration: panel(color: AppColors.bg, radius: 24),
                    clipBehavior: Clip.antiAlias,
                    child: visible.isEmpty
                        ? Row(children: [
                            const SizedBox(width: 14),
                            Expanded(
                                child: Text(
                                    app.placesLoading
                                        ? (isEn ? 'Loading places…' : 'جاري تحميل الأماكن…')
                                        : _savedOnly && !app.signedIn
                                            ? (isEn ? 'Sign in to save places' : 'سجّل دخول حتى تحفظ أماكنك')
                                            : (isEn ? 'No matching places' : 'ماكو أماكن مطابقة'),
                                    style: Txt.footnote)),
                            TextButton(
                                onPressed: () => setState(() {
                                      _search.clear();
                                      _area = null;
                                      _filter = VenueFilter.all;
                                      _savedOnly = false;
                                      _expandedMap = false;
                                    }),
                                child: Text(isEn ? 'Reset' : 'مسح الفلاتر'))
                          ])
                        : GestureDetector(
                            onVerticalDragStart: (_) => _drag = 0,
                            onVerticalDragUpdate: (d) => _drag += d.delta.dy,
                            onVerticalDragEnd: (details) {
                              final speed = details.primaryVelocity ?? 0;
                              if (_drag.abs() > 26 || speed.abs() > 200)
                                _resize(_drag.abs() > 26 ? _drag > 0 : speed > 0);
                            },
                            child: Column(children: [
                              GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _resize(!_expandedMap),
                                  child: SizedBox(
                                      width: double.infinity,
                                      height: 13,
                                      child: Center(
                                          child: Container(
                                              width: 34,
                                              height: 4,
                                              decoration: BoxDecoration(
                                                  color: AppColors.secondary.withValues(alpha: .35),
                                                  borderRadius: BorderRadius.circular(4)))))),
                              Expanded(
                                  child: PageView.builder(
                                      key: ValueKey(key),
                                      controller: _pages,
                                      itemCount: visible.length,
                                      onPageChanged: (i) {
                                        if (visible[i].id != _selectedId) {
                                          _select(visible[i], visible, fromCards: true);
                                        }
                                      },
                                      itemBuilder: (_, i) => _MapCard(
                                          key: ValueKey(visible[i].id),
                                          place: visible[i],
                                          me: _me,
                                          compact: compact,
                                          onClose: () => _resize(true))))
                            ]),
                          ),
                  )),
          ]);
        }))
      ]);
    })));
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.label, required this.icon, required this.onTap, this.busy = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool busy;
  @override
  Widget build(BuildContext context) => Container(
      decoration: panel(radius: 14),
      child: IconButton(
          tooltip: label,
          style: IconButton.styleFrom(
              minimumSize: const Size.square(40), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          onPressed: busy ? null : onTap,
          icon: busy
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(icon, size: 21, color: AppColors.accentInk)));
}

class _DiscoveryPins extends StatelessWidget {
  const _DiscoveryPins({required this.places, required this.selected, required this.onSelect});
  final List<Place> places;
  final Place? selected;
  final ValueChanged<Place> onSelect;

  Future<void> _pick(BuildContext context, List<Place> group) async {
    if (group.length == 1) {
      onSelect(group.first);
      return;
    }
    final place = await showModalBottomSheet<Place>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              for (final p in group)
                ListTile(
                    leading: Icon(VenueFilter.of(p).icon),
                    title: Text(p.name),
                    subtitle: Text(p.area),
                    onTap: () => Navigator.pop(sheet, p))
            ])));
    if (place != null && context.mounted) onSelect(place);
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    // Show one tappable pin for overlapping venues, with the selected one first.
    final groups = <(Offset, List<Place>)>[];
    for (final p in [if (selected != null) selected!, ...places.where((p) => p.id != selected?.id)]) {
      final point = camera.latLngToScreenOffset(latLngOf(p)!);
      if (!(Offset.zero & camera.nonRotatedSize).inflate(48).contains(point)) continue;
      final near = groups.where((g) => (g.$1 - point).distanceSquared < 47 * 47).firstOrNull;
      if (near == null) {
        groups.add((point, [p]));
      } else {
        near.$2.add(p);
      }
    }
    return MarkerLayer(markers: [
      for (final (offset, group) in groups.reversed)
        Marker(
            point: latLngOf(group.first)!,
            width: 48,
            height: 56,
            alignment: Alignment.topCenter,
            child: Semantics(
                button: true,
                label: group.first.name,
                selected: group.first.id == selected?.id,
                child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _pick(context, group),
                    child: _VenuePin(
                      place: group.first,
                      selected: group.first.id == selected?.id,
                      count: group.length,
                      labelLeft: offset.dx > camera.nonRotatedSize.width * .5,
                      labelBelow: offset.dy < 65,
                    ))))
    ]);
  }
}

class _VenuePin extends StatelessWidget {
  const _VenuePin(
      {required this.place,
      required this.selected,
      required this.count,
      required this.labelLeft,
      required this.labelBelow});
  final Place place;
  final bool selected, labelLeft, labelBelow;
  final int count;
  @override
  Widget build(BuildContext context) {
    final side = selected ? 34.0 : 29.0;
    final fill = selected ? AppColors.accent : AppColors.surface;
    const highlight = Color(0xffedfc72);
    return Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
      if (selected)
        Positioned(
            bottom: -5,
            child: Container(
                width: 32,
                height: 12,
                decoration: const BoxDecoration(
                    color: lime,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Color(0x77d4f000), spreadRadius: 6)]))),
      Positioned(
          bottom: side * .19,
          child: Transform.rotate(
              angle: 0.785398,
              child: Container(
                  height: side,
                  width: side,
                  decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(side),
                          topRight: Radius.circular(side),
                          bottomLeft: Radius.circular(side),
                          bottomRight: const Radius.circular(3)),
                      border: Border.all(color: selected ? highlight : AppColors.surface, width: 2),
                      boxShadow: const [
                        BoxShadow(color: Color(0x440f0802), offset: Offset(4, 4), blurRadius: 8)
                      ]),
                  child: Transform.rotate(
                      angle: -0.785398,
                      child: Icon(VenueFilter.of(place).icon,
                          color: selected ? Colors.white : AppColors.accentInk, size: selected ? 20 : 17))))),
      if (selected)
        Positioned(
            left: labelLeft ? null : 39,
            right: labelLeft ? 39 : null,
            bottom: labelBelow ? -15 : 15,
            child: IgnorePointer(
                child: Container(
                    constraints: const BoxConstraints(maxWidth: 100),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                        color: highlight,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white),
                        boxShadow: const [
                          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2))
                        ]),
                    child: Text(place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.black, fontSize: 11, fontWeight: FontWeight.bold))))),
      if (count == 1 && place.reviewCount > 0)
        Positioned(
            top: 1,
            right: -5,
            child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: selected ? highlight : AppColors.accent,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.surface)),
                child: Text(place.rating.toStringAsFixed(1),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: selected ? Colors.black : Colors.white)))),
      if (count > 1)
        Positioned(
            top: 5,
            left: labelLeft ? null : 0,
            right: labelLeft ? 0 : null,
            child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white)),
                child: Text('$count',
                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))))
    ]);
  }
}

class _MapCard extends StatefulWidget {
  const _MapCard(
      {super.key, required this.place, required this.me, required this.compact, required this.onClose});
  final Place place;
  final LatLng? me;
  final bool compact;
  final VoidCallback onClose;
  @override
  State<_MapCard> createState() => _MapCardState();
}

class _MapCardState extends State<_MapCard> {
  int _photo = 0;
  @override
  Widget build(BuildContext context) {
    final p = widget.place;
    final photos = p.photos;
    final i = _photo < photos.length ? _photo : 0;
    final meta = [p.price, p.typeLabel, venueDistance(p, widget.me)].where((v) => v.isNotEmpty).join('  ·  ');
    final close = IconButton.filled(
        tooltip: isEn ? 'Close preview' : 'غلق البطاقة',
        style: IconButton.styleFrom(backgroundColor: AppColors.surface, foregroundColor: AppColors.label),
        onPressed: widget.onClose,
        icon: const Icon(Icons.close, size: 19));
    final name = Text(p.name,
        style: Txt.headline.copyWith(fontWeight: FontWeight.w800),
        maxLines: 1,
        overflow: TextOverflow.ellipsis);
    final rating = Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.star_rounded, color: AppColors.star, size: 18),
      Text(p.reviewCount == 0 ? (isEn ? 'New' : 'جديد') : '${p.rating.toStringAsFixed(1)} (${p.reviewCount})',
          style: Txt.footnote),
      const SizedBox(width: 9),
      Flexible(child: Text(meta, style: Txt.footnote, overflow: TextOverflow.ellipsis, maxLines: 1))
    ]);
    return Material(
        color: Colors.transparent,
        child: InkWell(
            onTap: () => context.push('/place/${p.id}'),
            child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                child: widget.compact
                    ? Row(children: [
                        Expanded(
                            child: FittedBox(
                                alignment: AlignmentDirectional.centerStart,
                                fit: BoxFit.scaleDown,
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [name, Text(meta, style: Txt.caption)]))),
                        close
                      ])
                    : Column(children: [
                        Expanded(
                            child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: Stack(fit: StackFit.expand, children: [
                                  PlaceImage(url: photos.isEmpty ? null : photos[i], fallback: p.color),
                                  if (photos.isEmpty)
                                    Center(
                                        child: Icon(VenueFilter.of(p).icon,
                                            size: 32, color: AppColors.accentInk)),
                                  PositionedDirectional(
                                      end: 2,
                                      top: 0,
                                      child: Row(children: [HeartButton(place: p, size: 38), close])),
                                  if (photos.length > 1)
                                    PositionedDirectional(
                                        start: 5,
                                        bottom: 4,
                                        child: TextButton.icon(
                                            onPressed: () => setState(() => _photo = (i + 1) % photos.length),
                                            style: TextButton.styleFrom(
                                                backgroundColor: Colors.black54,
                                                foregroundColor: Colors.white,
                                                tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                                            icon: const Icon(Icons.collections_outlined, size: 15),
                                            label: Text('${i + 1}/${photos.length}',
                                                textDirection: TextDirection.ltr)))
                                ]))),
                        const SizedBox(height: 5),
                        Row(children: [
                          const SizedBox(width: 6),
                          Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            name,
                            rating,
                            if (p.hours.isNotEmpty) OpenStatusText(p, size: 12)
                          ])),
                          IconButton.filled(
                              tooltip: isEn ? 'Directions' : 'الاتجاهات',
                              style: IconButton.styleFrom(
                                  backgroundColor: AppColors.accent, foregroundColor: Colors.white),
                              onPressed: () => openDirections(context, p),
                              icon: const Icon(Icons.near_me_outlined))
                        ])
                      ]))));
  }
}
