import 'dart:ui' show ImageFilter;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import '../../widgets/glass_surface.dart';
import '../../utils/logic.dart';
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

// Venue hours follow local time in Iraq even when the device is abroad.
DateTime _baghdadNow() => DateTime.now().toUtc().add(const Duration(hours: 3));

Widget _openingLabel(Place place, {double size = 13}) {
  final status = openStatus(place.hours, _baghdadNow());
  if (status.state == OpenState.unknown) return const SizedBox.shrink();
  return Text(status.label,
      style: TextStyle(color: openStatusColor(status.state), fontSize: size, fontWeight: FontWeight.w600),
      maxLines: 1,
      overflow: TextOverflow.ellipsis);
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with TickerProviderStateMixin {
  final _map = MapController();
  final _search = TextEditingController();
  VenueFilter _filter = VenueFilter.all;
  String? _area;
  bool _savedOnly = false;
  late final _pan = AnimationController(vsync: this, duration: const Duration(milliseconds: 350));
  VoidCallback? _move;
  double _top = 0, _bottom = 0;
  double _side = 0;
  Offset get _offset => Offset(-_side / 2, (_top - _bottom) / 2 + 14);

  void _center(LatLng target, double zoom, {bool restore = false}) {
    _pan.stop();
    if (_move != null) _pan.removeListener(_move!);
    final start = _map.camera;
    final offset = restore ? Offset.zero : _offset;
    if (MediaQuery.disableAnimationsOf(context)) {
      _map.move(target, zoom, offset: offset);
      return;
    }
    _move = () {
      final t = Curves.easeOutCubic.transform(_pan.value);
      final point = LatLng(start.center.latitude + (target.latitude - start.center.latitude) * t,
          start.center.longitude + (target.longitude - start.center.longitude) * t);
      _map.move(point, start.zoom + (zoom - start.zoom) * t, offset: offset * t);
    };
    _pan
      ..addListener(_move!)
      ..forward(from: 0);
  }

  final _sheet = DraggableScrollableController();
  final _moved = ValueNotifier(false);
  ScrollController? _list;
  LatLngBounds? _bounds;
  String? _type;
  bool _open = false, _rated = false, _near = false;
  int? _price;
  String? _selectedId;
  (LatLng, double)? _returnCamera;
  bool _locating = false;
  bool _ready = false;
  LatLng? _me;
  double _min = .2, _mid = .46, _max = .94;
  bool _fitted = false;
  final _headKey = GlobalKey();
  double _head = 0;

  /// The glass header floats over the map; its real height sets the visible part.
  void _measure() {
    final h = _headKey.currentContext?.size?.height ?? 0;
    if ((h - _head).abs() < .5) return;
    setState(() => _head = h);
    if (_fitted && _selectedId == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fit(_visible(context.read<AppState>()));
      });
    }
  }
  final _chips = ScrollController();

  @override
  void dispose() {
    _pan.dispose();
    _moved.dispose();
    _sheet.dispose();
    _chips.dispose();
    _search.dispose();
    _map.dispose();
    super.dispose();
  }

  void _snap(double to) {
    if (!_sheet.isAttached) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _sheet.jumpTo(to);
    } else {
      _sheet.animateTo(to, duration: const Duration(milliseconds: 290), curve: Curves.easeOutCubic);
    }
  }

  void _releaseHandle(double speed) {
    if (!_sheet.isAttached) return;
    final current = _sheet.size;
    final stops = [_min, _mid, _max];
    final target = speed.abs() < 380
        ? stops.reduce((a, b) => (current - a).abs() < (current - b).abs() ? a : b)
        : speed < 0
            ? stops.firstWhere((v) => v > current + .04, orElse: () => _max)
            : stops.lastWhere((v) => v < current - .04, orElse: () => _min);
    _snap(target);
  }

  void _reset() {
    _area = null;
    _bounds = null;
    _filter = VenueFilter.all;
    _savedOnly = false;
    _open = false;
    _rated = false;
    _price = null;
    _type = null;
    _near = false;
    _search.clear();
  }

  void _change(VoidCallback fn, {bool fit = false}) {
    setState(fn);
    if (_list?.hasClients == true) _list!.jumpTo(0);
    if (_sheet.isAttached && _sheet.size < _mid - .01) _snap(_mid);
    if (fit && _bounds == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fit(_visible(context.read<AppState>()));
      });
    }
  }

  List<Place> _visible(AppState app) {
    final query = _search.text.trim().toLowerCase();
    final now = _baghdadNow();
    final results = app.places
        .where((p) =>
            p.hasLocation &&
            (_bounds == null || _bounds!.contains(latLngOf(p)!)) &&
            (_area == null || p.area == _area) &&
            (!_savedOnly || app.favorites.contains(p.id)) &&
            (_filter == VenueFilter.all || VenueFilter.of(p) == _filter) &&
            (!_open || openStatus(p.hours, now).isOpen) &&
            (!_rated || p.rating >= 4 && p.reviewCount > 0) &&
            (_price == null || _price == p.priceLevel) &&
            (_type == null || _type == p.typeLabel) &&
            (query.isEmpty ||
                [p.name, p.typeLabel, p.area, ...p.tags].join(' ').toLowerCase().contains(query)))
        .toList();
    final origin = _me;
    if (_near && origin != null) {
      const distance = Distance();
      final distances = {for (final p in results) p.id: distance(origin, latLngOf(p)!)};
      results.sort((a, b) => distances[a.id]!.compareTo(distances[b.id]!));
    } else {
      results.sort((a, b) =>
          b.rating == a.rating ? b.reviewCount.compareTo(a.reviewCount) : b.rating.compareTo(a.rating));
    }
    return results;
  }

  void _select(Place place) {
    if (!_ready) return;
    _returnCamera ??= (_map.camera.center, _map.camera.zoom);
    HapticFeedback.selectionClick();
    setState(() => _selectedId = place.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selectedId == place.id) _center(latLngOf(place)!, _map.camera.zoom.clamp(13.5, 18));
    });
  }

  void _close() {
    _pan.stop();
    final previous = _returnCamera;
    _returnCamera = null;
    setState(() => _selectedId = null);
    if (previous != null) _center(previous.$1, previous.$2, restore: true);
  }

  void _searchHere() {
    final camera = _map.camera;
    final size = camera.nonRotatedSize;
    final end = (size.height - (_side > 0 ? _bottom : _sheet.pixels) - 5).clamp(0.0, size.height);
    final bounds = LatLngBounds(camera.screenOffsetToLatLng(Offset(0, _top)),
        camera.screenOffsetToLatLng(Offset(size.width - _side, end)));
    _moved.value = false;
    _change(() {
      _bounds = bounds;
      _area = null;
    });
  }

  Future<void> _searchPlaces() async {
    var input = _search.text;
    final result = await showAppSheet<String>(context,
        title: isEn ? 'Search the map' : 'بحث بالخريطة',
        builder: (ctx) => TextFormField(
            autofocus: true,
            initialValue: input,
            onChanged: (v) => input = v,
            textInputAction: TextInputAction.search,
            onFieldSubmitted: (value) => Navigator.pop(ctx, value),
            decoration: InputDecoration(
                hintText: isEn ? 'Name, cuisine or area' : 'مكان، مطبخ أو منطقة',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                    icon: const Icon(Icons.arrow_forward), onPressed: () => Navigator.pop(ctx, input)))));
    if (mounted && result != null) {
      _change(() {
        _bounds = null;
        _search.text = result;
      }, fit: true);
    }
  }

  Future<void> _options(String title, List<String> items, String? active, ValueChanged<String?> set) async {
    final result = await showGlassSheet<int>(context,
        builder: (ctx) => SafeArea(
                child: ListView(shrinkWrap: true, children: [
              Padding(padding: const EdgeInsets.all(16), child: Text(title, style: Txt.title2)),
              for (final (i, item) in <String?>[null, ...items].indexed)
                ListTile(
                    title: Text(item ?? (isEn ? 'All' : 'الكل')),
                    trailing: active == item ? const Icon(Icons.check) : null,
                    onTap: () => Navigator.pop(ctx, i))
            ])));
    if (mounted && result != null) _change(() => set(result == 0 ? null : items[result - 1]), fit: true);
  }

  void _category(VenueFilter f, {bool saved = false}) {
    // Tapping the active tile again goes back to everything.
    if (!saved && f == _filter && f != VenueFilter.all) f = VenueFilter.all;
    _change(() {
      _filter = f;
      _savedOnly = saved;
      _type = null;
      _open = false;
      _rated = false;
      _price = null;
    }, fit: true);
    if (_chips.hasClients) _chips.jumpTo(0);
  }

  Widget _filters(AppState app) {
    final active = _filter != VenueFilter.all || _savedOnly;
    final types = app.places
        .where((p) => p.hasLocation && VenueFilter.of(p) == _filter)
        .map((p) => p.typeLabel)
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final cuisine =
        _filter == VenueFilter.restaurant ? (isEn ? 'Cuisines' : 'نوع المطبخ') : (isEn ? 'Type' : 'النوع');
    final price = isEn ? 'Price' : 'السعر';
    final prices = [for (int i = 1; i <= 4; i++) r'$' * i];
    return SingleChildScrollView(
        key: ValueKey(active),
        controller: _chips,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
        child: Row(children: [
          if (active) ...[
            if (_savedOnly)
              _chip(isEn ? 'Saved' : 'المحفوظات', () => _category(VenueFilter.all), selected: true, close: true),
            _chip(isEn ? 'Open now' : 'مفتوح الآن', () => _change(() => _open = !_open),
                selected: _open, icon: Icons.schedule),
            if (!_savedOnly && types.isNotEmpty)
              _chip(_type ?? cuisine, () => _options(cuisine, types, _type, (v) => _type = v),
                  selected: _type != null, menu: true),
            _chip(isEn ? '4+ stars' : '٤ نجوم وأكثر', () => _change(() => _rated = !_rated),
                selected: _rated, icon: Icons.star_outline),
            _chip(
                _price == null ? price : r'$' * _price!,
                () => _options(
                    price, prices, _price == null ? null : r'$' * _price!, (v) => _price = v?.length),
                selected: _price != null,
                menu: true),
          ] else ...[
            _chip(isEn ? 'Discover' : 'اكتشف', () => _change(_reset, fit: true),
                selected: !_open && !_rated && _area == null && _search.text.isEmpty),
            _chip(isEn ? 'Saved' : 'المحفوظات', () => _category(VenueFilter.all, saved: true),
                icon: Icons.favorite_border),
            _chip(isEn ? 'Open now' : 'مفتوح الآن', () => _change(() => _open = !_open),
                selected: _open, icon: Icons.schedule),
            _chip(isEn ? '4+ stars' : '٤ نجوم وأكثر', () => _change(() => _rated = !_rated),
                selected: _rated, icon: Icons.star_outline),
          ],
        ]));
  }

  Future<void> _pickArea(AppState app) {
    final areas = app.places
        .where((p) => p.hasLocation)
        .map((p) => p.area)
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return _options(isEn ? 'Area' : 'المنطقة', areas, _area, (v) {
      _area = v;
      _bounds = null;
    });
  }

  /// Logo, title, search with the area, and the category tiles, frosted over the map.
  Widget _header(AppState app, {required bool full, required bool tiles, required double top}) {
    final hint = _search.text.isEmpty ? (isEn ? 'Search venues, cuisine…' : 'دوّر مكان أو مطبخ…') : _search.text;
    final bar = Container(
        height: 50,
        decoration: glassBox(radius: 25),
        child: Row(children: [
          Expanded(
              child: Tooltip(
                  message: isEn ? 'Search map' : 'بحث بالخريطة',
                  child: InkWell(
                      borderRadius: BorderRadius.circular(25),
                      onTap: _searchPlaces,
                      child: Padding(
                          padding: const EdgeInsetsDirectional.only(start: 16, end: 8),
                          child: Row(children: [
                            const Icon(Icons.search, size: 21),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Text(hint,
                                    style: Txt.footnote.copyWith(
                                        fontSize: 15,
                                        color: _search.text.isEmpty ? AppColors.secondary : AppColors.label),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis)),
                          ]))))),
          Container(width: 1, height: 24, color: AppColors.chevron),
          InkWell(
              borderRadius: BorderRadius.circular(25),
              onTap: () => _pickArea(app),
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(children: [
                    Icon(Icons.location_on, size: 18, color: AppColors.accentInk),
                    const SizedBox(width: 4),
                    ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 96),
                        child: Text(_area ?? (isEn ? 'Baghdad' : 'بغداد'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.accentInk))),
                    Icon(Icons.expand_more, size: 18, color: AppColors.accentInk),
                  ]))),
        ]));
    return _Frost(
        child: Padding(
            padding: EdgeInsets.only(top: top + 2, bottom: 10),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (full)
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const OutlyHeader(),
                      OutlyTitle(
                          isEn ? 'Map Discovery' : 'اكتشف الخريطة',
                          isEn
                              ? 'Restaurants, cafés, games and sports in Baghdad.'
                              : 'مطاعم وكافيهات وألعاب ورياضة ببغداد.'),
                    ])),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: bar),
              if (tiles) ...[
                const SizedBox(height: 10),
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: VenueCategories(active: _filter, onSelected: _category)),
              ],
            ])));
  }

  Widget _chip(String label, VoidCallback action,
      {IconData? icon, bool selected = false, bool close = false, bool menu = false}) {
    final fg = selected ? AppColors.onAccent : AppColors.label;
    return Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: Semantics(
            selected: selected,
            button: true,
            child: Container(
                decoration: glassBox(radius: 20, color: selected ? AppColors.accent : null, lifted: false),
                child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: action,
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 15),
                        child: SizedBox(
                            height: 40,
                            child: Row(children: [
                              if (icon != null) ...[
                                Icon(icon, color: fg, size: 18),
                                const SizedBox(width: 6)
                              ],
                              Text(label,
                                  style: TextStyle(fontWeight: FontWeight.w600, color: fg, fontSize: 14)),
                              if (close || menu) ...[
                                const SizedBox(width: 6),
                                Icon(close ? Icons.close : Icons.expand_more, size: 17, color: fg)
                              ]
                            ]))))))));
  }

  Widget _feed(AppState app, List<Place> places, ScrollController scroll, double bottom, double width) {
    _list = scroll;
    final discover =
        _filter == VenueFilter.all && !_savedOnly && _search.text.isEmpty && _bounds == null && _area == null;
    final groups = <String, List<Place>>{};
    if (discover) {
      for (final p in places) {
        final title = switch (p.category) {
          PlaceCategory.restaurant => isEn ? 'Top restaurants' : 'مطاعم تستاهل التجربة',
          PlaceCategory.cafe => isEn ? 'Coffee stops' : 'كافيهات نقترحها إلك',
          PlaceCategory.entertainment => isEn ? 'Things to do' : 'طلعات ونشاطات',
          PlaceCategory.health_beauty => isEn ? 'Health & beauty' : 'صحة وجمال',
        };
        (groups[title] ??= []).add(p);
      }
    }
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final w = (width * .49).clamp(150.0, 255.0);
    return CustomScrollView(
        controller: scroll,
        physics: const ClampingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          PinnedHeaderSliver(
              child: ClipRect(child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    GestureDetector(
                        key: const ValueKey('venueHandle'),
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragUpdate: (d) {
                          final dy = d.primaryDelta ?? 0;
                          _sheet.jumpTo((_sheet.size - _sheet.pixelsToSize(dy)).clamp(_min, _max));
                        },
                        onVerticalDragEnd: (d) => _releaseHandle(d.primaryVelocity ?? 0),
                        onVerticalDragCancel: () => _releaseHandle(0),
                        onTap: () => _snap(_sheet.size > _mid + .1 ? _min : _max),
                        child: Semantics(
                            button: true,
                            label: isEn ? 'Resize results' : 'تغيير حجم النتائج',
                            child: SizedBox(
                                height: 26,
                                width: double.infinity,
                                child: Center(
                                    child: Container(
                                        height: 5,
                                        width: 42,
                                        decoration: BoxDecoration(
                                            color: AppColors.label.withValues(alpha: .27),
                                            borderRadius: BorderRadius.circular(9))))))),
                    _filters(app),
                    const SizedBox(height: 12)
                  ])))),
          if (_bounds != null || _search.text.isNotEmpty)
            SliverToBoxAdapter(
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(children: [
                      if (_bounds != null)
                        _chip(isEn ? 'This area' : 'هاي المنطقة',
                            () => _change(() => _bounds = null, fit: true),
                            close: true),
                      if (_search.text.isNotEmpty)
                        InputChip(
                            label: Text(_search.text, overflow: TextOverflow.ellipsis),
                            onDeleted: () => _change(_search.clear, fit: true))
                    ]))),
          if (places.isEmpty)
            SliverToBoxAdapter(
                child: Padding(
                    padding: const EdgeInsets.all(25),
                    child: Column(children: [
                      if (app.placesLoading)
                        const CircularProgressIndicator.adaptive()
                      else if (app.placesError != null)
                        ErrorRetry(message: app.placesError!, onRetry: app.loadPlaces)
                      else ...[
                        Text(
                            _savedOnly
                                ? (isEn ? 'No saved places here' : 'ماكو أماكن محفوظة هنا')
                                : (isEn ? 'No matching places' : 'ماكو أماكن مطابقة'),
                            style: Txt.headline),
                        TextButton(
                            onPressed: () => _change(_reset, fit: true),
                            child: Text(isEn ? 'Reset filters' : 'مسح الفلاتر'))
                      ]
                    ])))
          else if (discover)
            for (final group in groups.entries) ...[
              SliverToBoxAdapter(
                  child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
                      child: Text(group.key, style: Txt.title3))),
              SliverToBoxAdapter(
                  child: SizedBox(
                      height: w * .82 + 122 * scale.clamp(1, 3),
                      child: ListView.separated(
                          key: PageStorageKey(group.key),
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          itemCount: group.value.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 14),
                          itemBuilder: (_, i) =>
                              SizedBox(width: w, child: _listing(group.value[i], w * .82)))))
            ]
          else ...[
            SliverToBoxAdapter(
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(children: [
                      Expanded(
                          child: Text(isEn ? '${places.length} results' : '${places.length} نتائج',
                              style: Txt.headline)),
                      TextButton.icon(
                          onPressed: () async {
                            if (!_near && _me == null) await _locate();
                            if (mounted && _me != null) _change(() => _near = !_near);
                          },
                          icon: Icon(_near ? Icons.star_border : Icons.near_me_outlined, size: 17),
                          label: Text(_near
                              ? (isEn ? 'Top rated' : 'الأعلى تقييماً')
                              : (isEn ? 'Nearest first' : 'الأقرب أولاً')))
                    ]))),
            SliverList.builder(
                itemCount: places.length,
                itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                    child: _listing(places[i], width * .42)))
          ],
          SliverToBoxAdapter(child: SizedBox(height: bottom + 22))
        ]);
  }

  Widget _listing(Place p, double height) {
    return Container(
        decoration: glassBox(),
        clipBehavior: Clip.antiAlias,
        child: Material(
        type: MaterialType.transparency,
        child: InkWell(
        onTap: () => context.push('/place/${p.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              height: height,
              child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
                  child: Stack(fit: StackFit.expand, children: [
                    PlaceImage(url: p.photos.firstOrNull, fallback: p.color),
                    if (p.photos.isEmpty)
                      Center(child: Icon(VenueFilter.of(p).icon, size: 38, color: AppColors.accentInk)),
                    PositionedDirectional(top: 7, end: 7, child: HeartButton(place: p, size: 40))
                  ]))),
          Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: Txt.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(
                    [
                      if (p.reviewCount > 0) '★ ${p.rating.toStringAsFixed(1)} (${p.reviewCount})',
                      venueDistance(p, _me)
                    ].join('  ·  '),
                    style: Txt.footnote,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text([p.price, p.typeLabel].where((e) => e.isNotEmpty).join('  ·  '),
                    style: Txt.footnote, maxLines: 1, overflow: TextOverflow.ellipsis),
                _openingLabel(p),
              ])),
        ]))));
  }

  void _fit(List<Place> places) {
    if (!_ready || places.isEmpty) return;
    _pan.stop();
    final points = places.map((p) => latLngOf(p)!).toList();
    if (points.length == 1) {
      _map.move(points.first, 15, offset: _offset);
      return;
    }
    final size = _map.camera.nonRotatedSize;
    if (size.height - _top - _bottom < 105 || size.width < 160) return;
    _map.fitCamera(CameraFit.coordinates(
        coordinates: points,
        padding: EdgeInsets.fromLTRB(44, _top + 44, _side + 70, _bottom + 12),
        maxZoom: 15));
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
        if (mounted) toast(context, tr('اسمح لـOutly يوصل لموقعك من الإعدادات'));
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 10)),
      );
      if (!mounted) return;
      final me = LatLng(pos.latitude, pos.longitude);
      setState(() => _me = me);
      _center(me, 14);
    } catch (_) {
      if (mounted) toast(context, tr('ما گدرنا نلگى موقعك هسة'));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final places = _visible(app);
    final selected = places.where((p) => p.id == _selectedId).firstOrNull;
    if (selected == null && _selectedId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedId != null) _close();
      });
    }
    final safe = MediaQuery.paddingOf(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Scaffold(body: LayoutBuilder(builder: (context, box) {
      final height = box.maxHeight;
      if (height <= 0 || box.maxWidth <= 0) return const SizedBox.shrink();
      final wide = box.maxWidth - safe.horizontal >= 680 && (box.maxWidth > height || box.maxWidth >= 900);
      final panelWidth = wide ? (box.maxWidth * .42).clamp(308.0, 420.0) : box.maxWidth;
      final edge = wide ? safe.right + 10 : 0.0;
      final wasWide = _side > 0;
      _side = wide ? panelWidth + edge : 0;
      if (wasWide != wide && _ready) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _snap(_mid);
          if (selected == null) {
            _fit(places);
          } else {
            _center(latLngOf(selected)!, _map.camera.zoom);
          }
        });
      }
      _max = ((height - safe.top - 5) / height).clamp(.55, .995);
      _min = ((safe.bottom + 83) / height).clamp(.12, _max - .12);
      _mid = (wide ? 0.78 : .4).clamp(_min + .06, _max - .04);
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final full = height >= 700 && scale < 1.4;
      final tiles = height >= 480;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _measure();
      });
      final compact = height - safe.vertical < 400 || MediaQuery.textScalerOf(context).scale(16) > 24;
      final cardHeight = compact ? 96.0 : 176.0;
      _top = _head > 0 ? _head : safe.top + (full ? 262 : tiles ? 140 : 66);
      _bottom = wide
          ? safe.bottom + 8
          : selected != null
              ? safe.bottom + cardHeight + 18
              : height * _mid;
      if (!_fitted && places.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _ready && !_fitted && _head > 0) {
            _fit(places);
            _fitted = true;
          }
        });
      }
      return Stack(fit: StackFit.expand, children: [
        FlutterMap(
            mapController: _map,
            options: MapOptions(
                initialCenter: baghdad,
                initialZoom: 12,
                minZoom: 9,
                maxZoom: 18,
                backgroundColor: AppColors.grouped,
                backgroundGridOptions: null,
                interactionOptions:
                    const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                onPositionChanged: (_, gesture) {
                  if (gesture) {
                    _pan.stop();
                    _moved.value = true;
                  }
                },
                onMapReady: () {
                  _ready = true;
                  if (!_fitted && places.isNotEmpty && _head > 0) {
                    _fit(places);
                    _fitted = true;
                  }
                },
                onTap: (_, __) {
                  if (selected != null) {
                    _close();
                    return;
                  }
                  if (_sheet.isAttached) _snap(_sheet.size > _min + .04 ? _min : _mid);
                }),
            children: [
              baseTiles(warm: true),
              if (_me != null)
                MarkerLayer(markers: [
                  Marker(point: _me!, width: 40, height: 40, child: const Center(child: MeDot()))
                ]),
              _DiscoveryPins(places: places, selected: selected, onSelect: _select)
            ]),
        Positioned(
            top: 0,
            left: 0,
            right: _side,
            child: KeyedSubtree(
                key: _headKey,
                child: Padding(
                    padding: EdgeInsets.only(left: safe.left, right: wide ? 0 : safe.right),
                    child: _header(app, full: full, tiles: tiles, top: safe.top)))),
        AnimatedBuilder(
            animation: Listenable.merge([_sheet, _moved]),
            builder: (_, child) {
              final bottom = wide
                  ? _bottom
                  : selected != null
                      ? _bottom
                      : _sheet.isAttached
                          ? _sheet.pixels
                          : height * _mid;
              return Stack(children: [
                if (height - bottom > _top + 28)
                  Positioned(left: safe.left + 4, bottom: bottom, child: const OsmAttribution()),
                if (height - bottom > _top + 112)
                  Positioned(
                      right: 12 + (_side > 0 ? _side : safe.right),
                      bottom: bottom + 12,
                      child: Column(children: [
                        _MapButton(
                            label: isEn ? 'My location' : 'موقعي',
                            icon: Icons.near_me_outlined,
                            onTap: _locate,
                            busy: _locating),
                        const SizedBox(height: 8),
                        _MapButton(
                            label: isEn ? 'Fit results' : 'اعرض النتائج',
                            icon: Icons.layers_outlined,
                            onTap: () => _fit(places))
                      ])),
                if (selected == null &&
                    height - bottom > _top + 74 &&
                    (_moved.value || bottom <= height * _min + 5))
                  Positioned(
                      bottom: bottom + 24,
                      left: safe.left,
                      right: _side + safe.right,
                      child: Center(
                          child: GlassSurface(
                              child: TextButton(
                                  onPressed: _searchHere,
                                  style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 22)),
                                  child: Text(isEn ? 'Search this area' : 'ابحث بهالمنطقة',
                                      style: Txt.headline)))))
              ]);
            }),
        Positioned.fill(
            key: const ValueKey('discoveryPanel'),
            left: box.maxWidth - panelWidth - edge,
            right: edge,
            child: Offstage(
                offstage: selected != null,
                child: DraggableScrollableSheet(
                    controller: _sheet,
                    initialChildSize: _mid,
                    minChildSize: _min,
                    maxChildSize: _max,
                    snap: true,
                    snapSizes: [_mid],
                    snapAnimationDuration: Duration(milliseconds: reduced ? 1 : 230),
                    shouldCloseOnMinExtent: false,
                    builder: (ctx, scroll) => _Frost(
                        radius: 28,
                        child: ScrollConfiguration(
                            behavior: ScrollConfiguration.of(ctx).copyWith(dragDevices: {
                              ...ScrollConfiguration.of(ctx).dragDevices,
                              PointerDeviceKind.mouse
                            }),
                            child: _feed(app, places, scroll, safe.bottom, panelWidth)))))),
        if (selected != null)
          Positioned(
              left: wide ? box.maxWidth - _side : safe.left + 14,
              right: wide ? edge : safe.right + 14,
              bottom: safe.bottom + 7,
              height: cardHeight,
              child: TweenAnimationBuilder<double>(
                  key: ValueKey(selected.id),
                  tween: Tween(begin: 0, end: 1),
                  duration: reduced ? Duration.zero : const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  builder: (_, value, child) => Transform.translate(
                      offset: Offset(0, (1 - value) * 60), child: Opacity(opacity: value, child: child)),
                  child: GestureDetector(
                      onVerticalDragEnd: (d) {
                        if ((d.primaryVelocity ?? 0) < -150) {
                          context.push('/place/${selected.id}');
                        } else {
                          _close();
                        }
                      },
                      child: GlassSurface(
                          radius: 28,
                          dense: true,
                          child: Padding(
                              padding: const EdgeInsets.all(4),
                              child:
                                  _MapCard(place: selected, me: _me, compact: compact, onClose: _close))))))
      ]);
    }));
  }
}

/// Frosted panel over the live map: the header and the results sheet.
class _Frost extends StatelessWidget {
  const _Frost({required this.child, this.radius = 0});
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final opaque = MediaQuery.highContrastOf(context);
    final corners = radius > 0
        ? BorderRadius.vertical(top: Radius.circular(radius))
        : const BorderRadius.vertical(bottom: Radius.circular(28));
    final body = DecoratedBox(
        decoration: BoxDecoration(
            color: opaque ? AppColors.bg : AppColors.glassSheet,
            borderRadius: corners,
            border: Border.all(color: AppColors.glassLine)),
        child: Material(type: MaterialType.transparency, child: child));
    return DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: corners,
            boxShadow: const [BoxShadow(color: Color(0x26071332), blurRadius: 18)]),
        child: ClipRRect(
            borderRadius: corners,
            child: opaque
                ? body
                : BackdropFilter(filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22), child: body)));
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.label, required this.icon, required this.onTap, this.busy = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool busy;
  @override
  Widget build(BuildContext context) => nativeGlass && !busy
      ? GlassIconButton(
          label: label,
          fallback: icon,
          onPressed: onTap,
          symbol: icon == Icons.near_me_outlined ? 'location' : 'square.3.layers.3d')
      : GlassSurface(
          dense: true,
          child: IconButton(
              tooltip: label,
              style: IconButton.styleFrom(
                  minimumSize: const Size.square(44), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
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
    final place = await showGlassSheet<Place>(context,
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
                    key: ValueKey('pin-${group.first.id}'),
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
    final side = selected ? 38.0 : 34.0;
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
                          bottomRight: const Radius.circular(4)),
                      border: Border.all(color: selected ? highlight : Colors.white, width: 1.6),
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
            top: 0,
            right: -9,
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
  const _MapCard({required this.place, required this.me, required this.compact, required this.onClose});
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
    final close = IconButton(
        tooltip: isEn ? 'Close preview' : 'غلق البطاقة',
        style: IconButton.styleFrom(
            minimumSize: const Size.square(36),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: AppColors.glassTile,
            side: BorderSide(color: AppColors.glassLine)),
        onPressed: widget.onClose,
        icon: const Icon(Icons.close, size: 18));
    final name = Text(p.name,
        style: Txt.headline.copyWith(fontWeight: FontWeight.w800),
        maxLines: 1,
        overflow: TextOverflow.ellipsis);
    return Material(
        color: Colors.transparent,
        child: InkWell(
            onTap: () => context.push('/place/${p.id}'),
            child: Padding(
                padding: const EdgeInsets.all(8),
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
                    : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(
                            flex: 42,
                            child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Stack(fit: StackFit.expand, children: [
                                  GestureDetector(
                                      onTap: photos.length > 1
                                          ? () => setState(() => _photo = (i + 1) % photos.length)
                                          : () => context.push('/place/${p.id}'),
                                      child: PlaceImage(url: photos.isEmpty ? null : photos[i], fallback: p.color)),
                                  if (photos.isEmpty)
                                    IgnorePointer(
                                        child: Center(
                                            child: Icon(VenueFilter.of(p).icon,
                                                size: 32, color: AppColors.accentInk))),
                                  PositionedDirectional(end: 0, top: 0, child: HeartButton(place: p, size: 36)),
                                  if (photos.length > 1)
                                    PositionedDirectional(
                                        start: 8,
                                        bottom: 8,
                                        child: IgnorePointer(
                                            child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(
                                                    color: const Color(0x99000000),
                                                    borderRadius: BorderRadius.circular(12)),
                                                child: Text('${i + 1}/${photos.length}',
                                                    textDirection: TextDirection.ltr,
                                                    style: const TextStyle(color: Colors.white, fontSize: 11)))))
                                ]))),
                        const SizedBox(width: 12),
                        Expanded(
                            flex: 58,
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [Expanded(child: name), close]),
                              const SizedBox(height: 2),
                              Row(children: [
                                Icon(Icons.star_rounded, color: AppColors.star, size: 18),
                                Text(
                                    p.reviewCount == 0
                                        ? (isEn ? 'New' : 'جديد')
                                        : ' ${p.rating.toStringAsFixed(1)} (${formatCount(p.reviewCount)})',
                                    style: Txt.footnote),
                                Container(
                                    width: 1,
                                    height: 13,
                                    margin: const EdgeInsets.symmetric(horizontal: 8),
                                    color: AppColors.chevron),
                                Icon(Icons.location_on, size: 15, color: AppColors.accentInk),
                                const SizedBox(width: 2),
                                Expanded(
                                    child: Text(venueDistance(p, widget.me),
                                        style: Txt.footnote, maxLines: 1, overflow: TextOverflow.ellipsis)),
                              ]),
                              Text([p.price, p.typeLabel].where((v) => v.isNotEmpty).join('  ·  '),
                                  style: Txt.footnote, maxLines: 1, overflow: TextOverflow.ellipsis),
                              _openingLabel(p, size: 12),
                              const Spacer(),
                              Row(children: [
                                Expanded(
                                    child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                            minimumSize: const Size(0, 44),
                                            padding: const EdgeInsets.symmetric(horizontal: 8),
                                            textStyle:
                                                const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                        onPressed: () => openDirections(context, p),
                                        icon: const Icon(Icons.near_me_outlined, size: 18),
                                        label: FittedBox(child: Text(tr('الاتجاهات'))))),
                                const SizedBox(width: 8),
                                Container(
                                    decoration: glassBox(radius: 16, lifted: false),
                                    child: VenueSave(p, bookmark: true)),
                              ]),
                            ])),
                      ]))));
  }
}
