import 'package:yalla_netla3/widgets/glass_surface.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart' show EventCard;
import 'package:yalla_netla3/l10n/tr.dart';

/// Full-screen search: text, category and mood filters, results best-rated first.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    this.initialQuery = '',
    this.initialCategory,
    this.initialMood,
    this.initialAmenity,
    this.initialOpenNow = false,
  });

  final String initialQuery;
  final PlaceCategory? initialCategory;
  final Mood? initialMood;
  final Amenity? initialAmenity;
  final bool initialOpenNow;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _query = TextEditingController(text: widget.initialQuery);
  late PlaceCategory? _category = widget.initialCategory;
  late Mood? _mood = widget.initialMood;
  late final Set<Amenity> _amenities = {if (widget.initialAmenity != null) widget.initialAmenity!};
  late bool _openNow = widget.initialOpenNow;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  String _header(int n) {
    final c = _category;
    final plain = _query.text.trim().isEmpty && _mood == null && _amenities.isEmpty && !_openNow;
    if (plain && c != null) return trf('{0} {1} ببغداد', [n, (c == PlaceCategory.entertainment ? tr('أماكن ترفيه') : c.label)]);
    if (plain && c == null) return tr('كل الأماكن');
    return n == 0 ? tr('ماكو نتائج') : trf('{0} نتيجة', [n]);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final results = filterPlaces(
      app.places,
      query: _query.text,
      mood: _mood,
      category: _category,
      amenities: _amenities,
      openNow: _openNow,
    )
      ..sort((a, b) {
        final r = b.rating.compareTo(a.rating);
        return r != 0 ? r : b.reviewCount.compareTo(a.reviewCount);
      });
    final term = normalizeArabic(_query.text.trim());
    final matchingVenues = filterPlaces(app.places, category: _category, mood: _mood,
      amenities: _amenities, openNow: _openNow).map((p) => p.id).toSet();
    final events = app.events.where((e) => term.isNotEmpty && matchingVenues.contains(e.placeId) &&
        normalizeArabic('${e.title} ${e.kind.label} ${e.details ?? ""}').contains(term)).toList();
    final autofocus = widget.initialQuery.isEmpty &&
        widget.initialCategory == null &&
        widget.initialMood == null &&
        widget.initialAmenity == null &&
        !widget.initialOpenNow;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(Gap.pad, 8, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: CupertinoSearchTextField(
                      padding: const EdgeInsetsDirectional.fromSTEB(6, 13, 6, 13),
                      decoration: glassBox(radius: Gap.field, lifted: false),
                      controller: _query,
                      autofocus: autofocus,
                      placeholder: tr('مطاعم، كافيهات، مناطق…'),
                      style: TextStyle(fontSize: 17, color: AppColors.label),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    onPressed: _close,
                    child: Text(tr('إلغاء'), style: TextStyle(fontSize: 17, color: AppColors.label)),
                  ),
                ],
              ),
            ),
            ChipsRow(children: [
              PillChip(
                label: tr('مفتوح هسة'),
                icon: AppIcons.clock,
                active: _openNow,
                onTap: () => setState(() => _openNow = !_openNow),
              ),
              for (final c in PlaceCategory.values)
                PillChip(
                  label: c.label,
                  icon: c.icon,
                  active: _category == c,
                  onTap: () => setState(() => _category = _category == c ? null : c),
                ),
              for (final m in Mood.values)
                PillChip(label: m.label, active: _mood == m, onTap: () => setState(() => _mood = _mood == m ? null : m)),
            ]),
            const SizedBox(height: 8),
            ChipsRow(children: [
              for (final a in Amenity.values)
                PillChip(
                  label: a.label,
                  icon: a.icon,
                  active: _amenities.contains(a),
                  onTap: () => setState(() => _amenities.contains(a) ? _amenities.remove(a) : _amenities.add(a)),
                ),
            ]),
            const SizedBox(height: 8),
            const Divider(height: 0.5),
            Expanded(
              child: app.placesLoading && app.places.isEmpty
                  ? const Center(child: CupertinoActivityIndicator(radius: 14))
                  : ListView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.only(top: 12, bottom: 24 + MediaQuery.paddingOf(context).bottom),
                      children: [
                        if (events.isNotEmpty) ...[
                          SectionHeader(isEn ? 'Events' : 'الفعاليات'),
                          for (final event in events)
                            Padding(padding: const EdgeInsets.fromLTRB(Gap.pad, 6, Gap.pad, 6), child: EventCard(event: event)),
                        ],
                        if (events.isEmpty || results.isNotEmpty) Padding(
                          padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(_header(results.length), style: Txt.title3),
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (events.isEmpty && results.isEmpty)
                          EmptyNote(tr('جرّب كلمة ثانية أو شيل أحد الفلاتر.'), icon: AppIcons.search)
                        else
                          for (final p in results) PlaceRow(place: p),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
