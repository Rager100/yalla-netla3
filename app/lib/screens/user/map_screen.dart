import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

enum _Filter { discover, saved, restaurant, cafe, entertainment }

extension on _Filter {
  String get label => switch (this) {
        _Filter.discover => 'اكتشف',
        _Filter.saved => 'المحفوظات',
        _Filter.restaurant => PlaceCategory.restaurant.label,
        _Filter.cafe => PlaceCategory.cafe.label,
        _Filter.entertainment => PlaceCategory.entertainment.label,
      };
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  _Filter _filter = _Filter.discover;
  String? _selected;

  List<Place> _visible(AppState app) => switch (_filter) {
        _Filter.discover => app.places,
        _Filter.saved => app.places.where((p) => app.favorites.contains(p.id)).toList(),
        _Filter.restaurant => app.places.where((p) => p.category == PlaceCategory.restaurant).toList(),
        _Filter.cafe => app.places.where((p) => p.category == PlaceCategory.cafe).toList(),
        _Filter.entertainment => app.places.where((p) => p.category == PlaceCategory.entertainment).toList(),
      };

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final visible = _visible(app);
    Place? selected;
    for (final p in visible) {
      if (p.id == _selected) selected = p;
    }
    selected ??= visible.isEmpty ? null : visible.first;

    return Column(
      children: [
        Expanded(
          flex: 11,
          child: _IllustratedMap(
            places: visible,
            selected: selected,
            onSelect: (p) => setState(() => _selected = p.id),
          ),
        ),
        Expanded(
          flex: 9,
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: ListView(
              padding: const EdgeInsets.only(top: 10, bottom: 110),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(color: AppColors.borderStrong, borderRadius: BorderRadius.circular(3)),
                  ),
                ),
                const SizedBox(height: 16),
                ChipsRow(children: [
                  for (final f in _Filter.values)
                    PillChip(label: f.label, active: _filter == f, onTap: () => setState(() => _filter = f)),
                ]),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                  child: Text(_filter == _Filter.saved ? 'محفوظاتك' : 'قريب منك هسة', style: Txt.h2),
                ),
                const SizedBox(height: 12),
                if (visible.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                    child: EmptyNote(app.signedIn
                        ? 'ما حافظت أي مكان بعد — دوس على القلب بصفحة أي مكان.'
                        : 'سجّل دخول حتى تحفظ أماكنك المفضلة.'),
                  )
                else
                  SizedBox(
                    height: 150,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                      itemCount: visible.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (_, i) => _NearCard(place: visible[i]),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Stylised map of Baghdad. Pins are placed with each place's map_x/map_y (percent).
/// Swap for flutter_map / Google Maps once real coordinates are verified.
class _IllustratedMap extends StatelessWidget {
  const _IllustratedMap({required this.places, required this.selected, required this.onSelect});

  final List<Place> places;
  final Place? selected;
  final ValueChanged<Place> onSelect;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      // Positions are stored left-to-right, so lay them out with physical (not directional) offsets.
      Offset at(Place p) => Offset(p.mapX / 100 * w, p.mapY / 100 * h);

      return ClipRect(
        child: Stack(
          children: [
            const Positioned.fill(child: CustomPaint(painter: _MapPainter())),
            _label('الكرادة', w * 0.70, h * 0.26),
            _label('الجادرية', w * 0.55, h * 0.82),
            _label('المنصور', w * 0.06, h * 0.30),
            _label('زيونة', w * 0.82, h * 0.08),
            for (final p in places) _pin(p, at(p), p.id == selected?.id),
            Positioned(
              left: w / 2 - 9,
              top: h / 2 - 9,
              child: Semantics(
                label: 'أنت هنا',
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.me,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [BoxShadow(color: AppColors.me.withValues(alpha: 0.3), spreadRadius: 6)],
                  ),
                ),
              ),
            ),
            if (selected != null && places.contains(selected)) _callout(context, selected!, at(selected!), w < 170 ? 8.0 : w - 158),
          ],
        ),
      );
    });
  }

  Widget _label(String text, double x, double y) => Positioned(
        left: x,
        top: y,
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textSoft,
            shadows: [Shadow(blurRadius: 2)],
          ),
        ),
      );

  Widget _pin(Place p, Offset o, bool active) {
    final size = active ? 54.0 : 48.0;
    return Positioned(
      left: o.dx - size / 2,
      top: o.dy - size / 2,
      child: Semantics(
        button: true,
        selected: active,
        label: p.name,
        child: GestureDetector(
          onTap: () => onSelect(p),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? AppColors.accent : Colors.white,
              border: Border.all(color: Colors.black, width: 3),
            ),
            child: Icon(p.category.icon, color: Colors.black, size: 20),
          ),
        ),
      ),
    );
  }

  Widget _callout(BuildContext context, Place p, Offset o, double maxLeft) {
    const width = 150.0;
    return Positioned(
      left: (o.dx - width / 2).clamp(8.0, maxLeft),
      top: o.dy + 32,
      width: width,
      child: GestureDetector(
        onTap: () => context.push('/place/${p.id}'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(10)),
          child: Column(
            children: [
              Text(p.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(p.typeLabel, style: Txt.xs),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  const _MapPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.mapBase);
    final grid = Paint()
      ..color = AppColors.mapLine
      ..strokeWidth = 2;
    for (double x = -size.height; x < size.width + size.height; x += 26) {
      canvas.drawLine(Offset(x, 0), Offset(x + size.height * 0.62, size.height), grid);
    }
    for (double x = -size.height; x < size.width + size.height; x += 34) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height * 0.65, 0), grid);
    }
    // the river (Tigris)
    final river = Paint()
      ..color = AppColors.river
      ..strokeWidth = 26
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(-20, size.height * 0.15)
      ..quadraticBezierTo(size.width * 0.55, size.height * 0.35, size.width + 20, size.height * 0.95);
    canvas.drawPath(path, river);
    // a park
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(size.width * 0.1, size.height * 0.08, 120, 90), const Radius.circular(40)),
      Paint()..color = const Color(0xFF1F3B2C),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _NearCard extends StatelessWidget {
  const _NearCard({required this.place});
  final Place place;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      child: InkWell(
        onTap: () => context.push('/place/${place.id}'),
        child: PlacePhoto(
          place: place,
          iconSize: 28,
          children: [
            PositionedDirectional(
              start: 12,
              end: 12,
              bottom: 12,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(8)),
                  child: Text(
                    '${place.name} — ${place.area}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
