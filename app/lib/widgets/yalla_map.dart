import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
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

// Dark mode: a softened grey inversion, so streets and labels read on black.
const _night = <double>[
  -0.18, -0.6, -0.06, 0, 228, //
  -0.18, -0.6, -0.06, 0, 228, //
  -0.18, -0.6, -0.06, 0, 232, //
  0, 0, 0, 1, 0, //
];

/// OpenStreetMap tiles. Before a large public launch, move to a commercial
/// tile provider (MapTiler, Stadia, …): OSM's own servers are for light use.
TileLayer baseTiles({bool warm=false}) {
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

/// Always-visible attribution, as OpenStreetMap requires.
class OsmAttribution extends StatelessWidget {
  const OsmAttribution({super.key, this.alignment = AlignmentDirectional.bottomEnd});
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: GestureDetector(
        onTap: () => launchUrl(Uri.parse('https://www.openstreetmap.org/copyright'), mode: LaunchMode.externalApplication),
        child: Container(
          margin: const EdgeInsets.all(6),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(color: AppColors.bg.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(4)),
          child: Text(
            '© OpenStreetMap',
            textDirection: TextDirection.ltr,
            style: TextStyle(fontSize: 10, color: AppColors.secondary),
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
              baseTiles(),
              MarkerLayer(markers: [
                for (final p in withLoc)
                  Marker(
                    point: LatLng(p.lat!, p.lng!),
                    width: 50,
                    height: 50,
                    child: Center(child: PlacePin(place: p, selected: f?.id == p.id)),
                  ),
              ]),
              const OsmAttribution(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Icon used by the "open in Maps" affordances.
const directionsIcon = AppIcons.arrow_turn_up_right;
