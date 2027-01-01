import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/google_tiles.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

/// Centre of Baghdad, the default view.
const baghdad = LatLng(33.3152, 44.3661);

LatLng? latLngOf(Place p) => p.hasLocation ? LatLng(p.lat!, p.lng!) : null;

/// Apple Maps on iPhone, Google Maps elsewhere.
Uri directionsUri(Place p) {
  final q = Uri.encodeComponent(trf('{0} {1} بغداد', [(p.name), (p.area)]));
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return p.hasLocation
        ? Uri.parse('https://maps.apple.com/?daddr=${p.lat},${p.lng}&q=$q')
        : Uri.parse('https://maps.apple.com/?q=$q');
  }
  return p.hasLocation
      ? Uri.parse('https://www.google.com/maps/dir/?api=1&destination=${p.lat},${p.lng}')
      : Uri.parse('https://www.google.com/maps/search/?api=1&query=$q');
}

Future<void> openDirections(BuildContext context, Place p) async {
  final ok = await launchUrl(directionsUri(p), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, tr('ما گدرنا نفتح الخرائط'));
}

// 40% desaturation plus a slight lift: a calm base map that lets pins stand out.
const _soften = <double>[
  0.528, 0.429, 0.043, 0, 14, //
  0.128, 0.829, 0.043, 0, 14, //
  0.128, 0.429, 0.443, 0, 14, //
  0, 0, 0, 1, 0, //
];

// Dark mode: a blue-grey inversion, so streets and labels read on black.
const _night = <double>[
  -0.16, -0.56, -0.06, 0, 244, //
  -0.15, -0.54, -0.06, 0, 244, //
  -0.13, -0.50, -0.06, 0, 249, //
  0, 0, 0, 1, 0, //
];

/// The map under our pins: Google's, in our colours and the app's language.
/// OpenStreetMap only stands in when the build has no Google key, or Google
/// cannot be reached or refuses it.
class BaseMap extends StatefulWidget {
  const BaseMap({super.key, this.warm = false});
  final bool warm;

  @override
  State<BaseMap> createState() => _BaseMapState();
}

class _BaseMapState extends State<BaseMap> {
  final _google = GoogleTiles.instance;
  bool _opening = false, _unreachable = false;
  Timer? _credit;
  TileLayer? _tiles;
  String? _sessionUrl;
  bool? _showingGoogle;

  @override
  void initState() {
    super.initState();
    _google.refused.addListener(_changed);
  }

  @override
  void dispose() {
    _credit?.cancel();
    _google.refused.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    try {
      await _google.open(dark: AppColors.isDark, english: isEn);
    } catch (_) {
      _unreachable = true;
    }
    _opening = false;
    _changed();
  }

  void _report(bool google) {
    if (_showingGoogle == google) return;
    _showingGoogle = google;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _google.showing.value = google;
    });
  }

  void _updateCredit(MapCamera camera) {
    _credit?.cancel();
    _credit = Timer(const Duration(milliseconds: 700), () {
      final b = camera.visibleBounds;
      _google.credit(
          dark: AppColors.isDark,
          english: isEn,
          zoom: camera.zoom.round(),
          north: b.north,
          south: b.south,
          east: b.east,
          west: b.west);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_google.available || _unreachable) {
      _credit?.cancel();
      _tiles = null;
      _report(false);
      return _openStreetMap(warm: widget.warm);
    }
    final url = _google.urlFor(dark: AppColors.isDark, english: isEn);
    if (url == null) {
      _tiles = null;
      _open();
      return const SizedBox.shrink();
    }
    _report(true);
    _updateCredit(MapCamera.of(context));
    // A camera change must not allocate another HTTP client or reset tile loading.
    if (_sessionUrl == url && _tiles != null) return _tiles!;
    _sessionUrl = url;
    return _tiles = TileLayer(
      key: ValueKey(url),
      urlTemplate: url,
      maxNativeZoom: 20,
      tileProvider: NetworkTileProvider(headers: {..._google.headers}),
      errorTileCallback: (_, error, __) {
        if (error is NetworkImageLoadException && GoogleTiles.isRefusal(error.statusCode)) _google.refused.value = true;
      },
    );
  }
}

TileLayer _openStreetMap({bool warm = false}) {
  const paper = <double>[
    .82,.09,.03,0,18,
    .04,.84,.04,0,13,
    .04,.08,.79,0,8,
    0,0,0,1,0,
  ];
  final matrix = AppColors.isDark ? _night : warm ? paper : _soften;
  return TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'app.yallanetla3.ios',
    maxNativeZoom: 19,
    tileBuilder: (context, tile, image) => ColorFiltered(colorFilter: ColorFilter.matrix(matrix), child: tile),
  );
}

/// Always-visible credit of the map on screen, as both Google and OpenStreetMap require.
class MapCredit extends StatelessWidget {
  const MapCredit({super.key, this.alignment = AlignmentDirectional.bottomEnd});
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final google = GoogleTiles.instance;
    return Align(
      alignment: alignment,
      child: ListenableBuilder(
        listenable: Listenable.merge([google.showing, google.copyright]),
        builder: (context, _) => GestureDetector(
          onTap: google.showing.value
              ? null
              : () => launchUrl(Uri.parse('https://www.openstreetmap.org/copyright'),
                  mode: LaunchMode.externalApplication),
          child: Container(
            margin: const EdgeInsets.all(6),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration:
                BoxDecoration(color: AppColors.bg.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(8)),
            // Google's name stays as they write it, in both languages.
            child: Text.rich(
              google.showing.value
                  ? TextSpan(children: [
                      TextSpan(text: 'Google Maps', style: TextStyle(fontSize: 12, color: AppColors.label)),
                      if (google.copyright.value.isNotEmpty) TextSpan(text: '  ${google.copyright.value}'),
                    ])
                  : const TextSpan(text: '© OpenStreetMap'),
              textDirection: TextDirection.ltr,
              style: TextStyle(fontSize: 10, color: AppColors.secondary),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round map pin with the category icon. Black when selected.
class PlacePin extends StatelessWidget {
  const PlacePin({super.key, required this.place, this.selected = false});

  final Place place;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.accentInk;
    final size = selected ? 46.0 : 38.0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: selected ? AppColors.accent : AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: selected ? const Color(0xffe7fa65) : AppColors.surface, width: 2.5),
        boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: Icon(place.category.icon, size: selected ? 22 : 18, color: selected ? Colors.white : ink),
    );
  }
}

/// "You are here".
class MeDot extends StatelessWidget {
  const MeDot({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: AppColors.me,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: [BoxShadow(color: AppColors.me.withValues(alpha: 0.25), spreadRadius: 8)],
      ),
    );
  }
}

/// Small, non-interactive map preview (home screen, place page).
class MiniMap extends StatelessWidget {
  const MiniMap({super.key, required this.places, this.height = 170, this.focus, this.zoom = 14.5});

  final List<Place> places;
  final double height;

  /// Centre on this place instead of fitting all of them.
  final Place? focus;
  final double zoom;

  @override
  Widget build(BuildContext context) {
    final withLoc = places.where((p) => p.hasLocation).toList();
    final pts = withLoc.map((p) => LatLng(p.lat!, p.lng!)).toList();
    final f = focus;
    final center = f != null && f.hasLocation ? LatLng(f.lat!, f.lng!) : (pts.isEmpty ? baghdad : pts.first);
    final fit = f == null && pts.length > 1
        ? CameraFit.coordinates(coordinates: pts, padding: const EdgeInsets.all(36), maxZoom: 15)
        : null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: height,
        child: IgnorePointer(
          child: FlutterMap(
            options: MapOptions(
              initialCenter: center,
              initialZoom: f == null && pts.length <= 1 ? 12 : zoom,
              initialCameraFit: fit,
              backgroundColor: AppColors.grouped,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
            ),
            children: [
              const BaseMap(),
              MarkerLayer(markers: [
                for (final p in withLoc)
                  Marker(
                    point: LatLng(p.lat!, p.lng!),
                    width: 50,
                    height: 50,
                    child: Center(child: PlacePin(place: p, selected: f?.id == p.id)),
                  ),
              ]),
              const MapCredit(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icon used by the "open in Maps" affordances.
const directionsIcon = Icons.near_me_outlined;
