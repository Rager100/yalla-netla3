import 'package:yalla_netla3/widgets/glass_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:latlong2/latlong.dart';
import '../l10n/tr.dart';
import '../models/models.dart';
import '../theme/app_icons.dart';
import '../theme/yalla_theme.dart';
import '../screens/admin/edit_mode.dart';
import '../state/app_state.dart';
import 'yalla_widgets.dart';

enum VenueFilter {
  restaurant('Restaurants', 'مطاعم', Icons.restaurant_outlined),
  cafe('Cafés', 'كافيهات', Icons.local_cafe_outlined),
  games('Games', 'ألعاب', AppIcons.gamecontroller),
  cinema('Cinema', 'سينما', Icons.movie_outlined),
  sports('Sports', 'رياضة', Icons.sports_tennis_outlined),

  /// Salons and pharmacies: on the map and in search, without a tile of their own.
  care('Health & beauty', 'صحة وجمال', Icons.spa_outlined),
  all('All', 'الكل', Icons.grid_view_rounded);

  const VenueFilter(this.english, this.arabic, this.icon);
  final String english, arabic;
  final IconData icon;
  String get label => isEn ? english : arabic;

  // Supabase stores a single entertainment category with more specific venue types.
  static final _cinema = RegExp('سينما|cinema|movie theatre|movie theater');
  static final _sports = RegExp(
      'رياضة|رياضي|ملعب|ملاعب|بادل|بادِل|تنس|كرة قدم|جيم|مسبح|padel|tennis|football|soccer|sports|gym|swimming');
  static VenueFilter of(Place p) {
    if (p.category == PlaceCategory.restaurant) return restaurant;
    if (p.category == PlaceCategory.cafe) return cafe;
    if (p.category == PlaceCategory.health_beauty) return care;
    final text = [p.typeLabel, p.name, ...p.tags].join(' ').toLowerCase();
    if (_cinema.hasMatch(text)) return cinema;
    if (_sports.hasMatch(text)) return sports;
    return games;
  }
}

class VenueCategories extends StatelessWidget {
  const VenueCategories({super.key, required this.active, required this.onSelected});
  final VenueFilter active;
  final ValueChanged<VenueFilter> onSelected;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
        final width = box.maxWidth.clamp(324.0 * scale.clamp(1.0, 2.0), 960.0);
        return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
                width: width,
                child: Row(children: [
                  for (final f in VenueFilter.values)
                    if (f != VenueFilter.care)
                    Expanded(
                        flex: f == VenueFilter.restaurant
                            ? 14
                            : f == VenueFilter.all
                                ? 10
                                : 11,
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Semantics(
                                selected: f == active,
                                button: true,
                                child: Container(
                                    decoration: glassBox(
                                        radius: 16, color: f == active ? AppColors.accent : AppColors.glassTile, lifted: false),
                                    child: Material(
                                    type: MaterialType.transparency,
                                    child: InkWell(
                                        borderRadius: BorderRadius.circular(16),
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          onSelected(f);
                                        },
                                        child: SizedBox(
                                            height: 60 + (scale - 1).clamp(0.0, 1.0) * 20,
                                            child: Column(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Icon(f.icon,
                                                      size: 22,
                                                      color: f == active ? Colors.white : AppColors.label),
                                                  const SizedBox(height: 4),
                                                  Padding(
                                                      padding: const EdgeInsets.symmetric(horizontal: 3),
                                                      child: FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          child: Text(f.label,
                                                              style: TextStyle(
                                                                  fontSize: 11.5,
                                                                  fontWeight: FontWeight.w500,
                                                                  color: f == active
                                                                      ? Colors.white
                                                                      : AppColors.label))))
                                                ])))))))),
                ])));
      });
}

String venueDistance(Place p, LatLng? me) {
  if (me == null || !p.hasLocation) return p.area;
  final meters = const Distance()(me, LatLng(p.lat!, p.lng!));
  if (meters < 1000) return '${meters.round()} ${isEn ? "m" : "م"}';
  return '${(meters / 1000).toStringAsFixed(1)} ${isEn ? "km" : "كم"}';
}

class VenueSave extends StatelessWidget {
  const VenueSave(this.place, {super.key, this.bookmark = false, this.overlay = false});
  final Place place;
  final bool bookmark, overlay;
  @override
  Widget build(BuildContext context) {
    if (context.select<AppState, bool>((app) => app.editing)) return EditPlaceButton(place);
    final fav = context.select<AppState, bool>((app) => app.favorites.contains(place.id));
    return IconButton(
        tooltip: isEn ? (fav ? 'Unsave' : 'Save') : (fav ? 'إزالة من المحفوظات' : 'حفظ'),
        onPressed: () async {
          if (!await requireSignIn(context) || !context.mounted) return;
          try {
            await context.read<AppState>().toggleFavorite(place.id);
          } catch (e) {
            if (context.mounted) toastError(context, e);
          }
        },
        style: IconButton.styleFrom(
            minimumSize: const Size.square(44),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap),
        icon: Container(
            padding: EdgeInsets.all(overlay ? 6 : 0),
            decoration: overlay ? const BoxDecoration(color: Colors.black54, shape: BoxShape.circle) : null,
            child: AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                switchInCurve: Curves.easeOutBack,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                child: Icon(
                    bookmark
                        ? (fav ? Icons.bookmark : Icons.bookmark_border)
                        : (fav ? Icons.favorite : Icons.favorite_border),
                    key: ValueKey(fav),
                    size: overlay ? 17 : 20,
                    color: fav
                        ? (overlay ? const Color(0xffecfa80) : AppColors.accentInk)
                        : overlay
                            ? Colors.white
                            : AppColors.label))));
  }
}
