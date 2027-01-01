part of 'explore_screen.dart';

/// Text saved in the dashboard, in English too when `en.dart` knows it.
String? _copy(Object? value) => value is String && value.trim().isNotEmpty ? tr(value.trim()) : null;

/// A text of a saved row or card. The dashboard writes Arabic in `key` and English in `key_en`.
String? _text(Map m, String key) {
  final own = m['${key}_en'];
  return isEn && own is String && own.trim().isNotEmpty ? own.trim() : _copy(m[key]);
}

List<Map> _items(Object? value) => value is List ? value.whereType<Map>().toList() : [];

class HomeLayout {
  final List<HomeRow> rows = [];
  final String? headline, searchHint;
  static const defaults = [
    'plans',
    'nearby',
    'banners',
    'events',
    'moods',
    'offers',
    'top',
    'areas',
    'recent',
    'ask'
  ];

  /// [all] keeps the hidden rows too, for edit mode.
  HomeLayout(Map config, {bool all = false})
      : headline = _text(config, 'headline'),
        searchHint = _text(config, 'searchHint') {
    final seen = <String>{};
    for (final r in [
      ..._items(config['sections']),
      for (final id in defaults) {'id': id}
    ]) {
      final id = _copy(r['id']);
      if (id == null ||
          (!defaults.contains(id) && !id.startsWith('custom-')) ||
          !seen.add(id) ||
          (r['visible'] == false && !all)) continue;
      final cards = _items(id == 'banners' ? config['banners'] : r['cards']);
      final columns = r['columns'];
      rows.add(HomeRow(id, _text(r, 'title'), columns is int ? columns.clamp(0, 4) : 0, cards, r));
    }
  }
}

class HomeRow {
  final String id;
  final String? title;
  final int columns;
  final List<Map> cards;

  /// As it is saved.
  final Map raw;
  bool get visible => raw['visible'] != false;
  HomeRow(this.id, this.title, this.columns, this.cards, [this.raw = const {}]);
  String label(String fallback) => title ?? fallback;
}

class _PlanStop {
  final Place place;
  final String? time, note;
  const _PlanStop(this.place, {this.time, this.note});

  String get summary => [if (time != null) time, place.name].join('  ');
}

List<_PlanStop> _planStops(Map card, AppState app) {
  final entries = _items(card['stops']);
  // Two-place plans written by older versions of the dashboard are still valid.
  if (entries.isEmpty) {
    entries.addAll([
      for (final key in ['place_id', 'second']) {'place_id': card[key]}
    ]);
  }
  final seen = <String>{};
  final stops = <_PlanStop>[];
  for (final entry in entries) {
    final id = _copy(entry['place_id']);
    if (id == null || !seen.add(id)) continue;
    final venue = app.placeById(id);
    if (venue == null) continue;
    final time = _copy(entry['time']);
    stops.add(_PlanStop(venue,
        time: time != null && RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(time) ? time : null,
        note: _copy(entry['note'])));
  }
  return stops;
}

bool _isItinerary(List<_PlanStop> stops) =>
    stops.length > 1 || stops.any((stop) => stop.note != null || stop.time != null);

String _countLabel(int count) => isEn ? '$count stops' : '$count محطات';

void _openItinerary(BuildContext context, String title, List<_PlanStop> stops) {
  if (stops.isEmpty) return;
  if (!_isItinerary(stops)) {
    context.push('/place/${stops.first.place.id}');
    return;
  }
  showAppSheet<void>(context,
      title: title,
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, stop) in stops.indexed) ...[
              if (i > 0) const Divider(height: 24),
              Row(children: [
                CircleAvatar(
                    radius: 15,
                    backgroundColor: AppColors.accent,
                    child: Text('${i + 1}',
                        style:
                            const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))),
                const SizedBox(width: 10),
                if (stop.time != null) ...[
                  Text(stop.time!, textDirection: TextDirection.ltr, style: Txt.headline),
                  const SizedBox(width: 10),
                ],
                if (stop.note != null) Expanded(child: Text(stop.note!, style: Txt.footnote)),
              ]),
              PlaceRow(
                  place: stop.place,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  onTap: () {
                    Navigator.pop(ctx);
                    context.push('/place/${stop.place.id}');
                  }),
            ]
          ]));
}

bool _liveOffer(Map card, AppState app) => app.offers.any((o) => o.placeId == _copy(card['place_id']));
bool _hasLiveOffer(HomeRow row, AppState app) => row.cards.any((c) => _liveOffer(c, app));

class HomeCards extends StatelessWidget {
  final HomeRow row;
  const HomeCards({super.key, required this.row});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    // Editing individual venues keeps the same card, rating and save controls.
    if (row.columns == 0 && const {'plans', 'nearby', 'top'}.contains(row.id)) {
      final plans = row.id == 'plans';
      final simple = row.cards.every((c) =>
          (plans || _items(c['stops']).isEmpty) &&
          [
            'image',
            'subtitle',
            'action',
            if (!plans) ...['title', 'second']
          ].every((k) => _copy(c[k]) == null));
      if (simple) {
        final items = <Map>[];
        final places = <Place>[];
        for (final card in row.cards) {
          final id = _copy(card['place_id']);
          final place = id == null ? null : app.placeById(id);
          if (place == null || card['visible'] == false || card['active'] == false) continue;
          items.add(card);
          places.add(place);
        }
        if (places.isEmpty) return const SizedBox.shrink();
        if (plans)
          return _Plans(label: row.title, options: places, local: app.places, choice: null, manual: items);
        final ranked = row.id == 'top';
        final title = row
            .label(ranked ? topTitle(places) : (isEn ? 'In Baghdad' : 'أماكن ببغداد'));
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Heading(title, action: () => _showPlaces(context, title, places)),
          _Venues(key: ValueKey(row.id), places: places, ranked: ranked && hasRatings(places), manual: true),
        ]);
      }
    }
    final cards = <Widget>[];
    for (final c in row.cards) {
      if (c['active'] == false || c['visible'] == false) continue;
      final id = _copy(c['place_id']);
      final p = id == null ? null : app.placeById(id);
      if (p == null && (id != null || row.id != 'banners')) continue;
      // Guests only see a venue under "offers" while it has an offer.
      final idle = row.id == 'offers' && !_liveOffer(c, app);
      if (idle && !app.editing) continue;
      final stops = _planStops(c, app);
      final itinerary = _isItinerary(stops);
      final title = _text(c, 'title') ?? p?.name ?? '';
      final image = _copy(c['image']);
      final compact = row.columns >= 3;
      final subtitle = idle
          ? (isEn ? 'No live offer, hidden from guests' : 'ماكو عرض فعّال، ما يبين للناس')
          : _text(c, 'subtitle') ??
          [
            if (p != null && title != p.name) p.name,
            if (stops.length > 1) stops[1].place.name,
          ].join(' · ');
      cards.add(Material(
          color: p?.color ?? AppColors.accent,
          borderRadius: BorderRadius.circular(compact ? 14 : 22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
              onTap: p == null ? null : () => _openItinerary(context, title, stops),
              child: Stack(fit: StackFit.expand, children: [
                if (image != null && image.startsWith('https://'))
                  PlaceImage(url: image, fallback: AppColors.accent)
                else if (p != null)
                  _Photo(p),
                _shade,
                Padding(
                    padding: EdgeInsets.all(compact ? 7 : 14),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                              child: Text(title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Txt.title1.copyWith(
                                      color: Colors.white,
                                      fontSize: compact
                                          ? 14
                                          : row.columns == 2
                                              ? 18
                                              : 24))),
                          if (subtitle.isNotEmpty)
                            Text(subtitle,
                                maxLines: compact ? 1 : 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Colors.white, fontSize: compact ? 11 : 14)),
                          if (p != null)
                            Text(
                                [
                                  _text(c, 'action') ??
                                      (itinerary
                                          ? (isEn ? 'View plan' : 'شوف الخطة')
                                          : (isEn ? 'View venue' : 'شوف المكان')),
                                  if (stops.length > 2) _countLabel(stops.length),
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: _citron, fontSize: compact ? 11 : 14, fontWeight: FontWeight.bold))
                        ]))
              ]))));
    }
    if (cards.isEmpty) return const SizedBox.shrink();
    final height = (row.columns >= 3
            ? 158.0
            : row.columns == 2
                ? 192.0
                : 228.0) *
        MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (row.title != null || row.id == 'plans') _Heading(row.label(isEn ? 'Tonight’s plan' : 'سهرة اليوم')),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth - 28;
        if (row.columns == 0)
          return SizedBox(
              height: height,
              child: ListView.separated(
                  key: PageStorageKey(row.id),
                  scrollDirection: Axis.horizontal,
                  padding: _edge,
                  itemCount: cards.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) =>
                      SizedBox(width: w * (cards.length == 1 ? 1 : .91), child: cards[i])));
        final n = row.columns.clamp(1, (w / 85).floor().clamp(1, 4));
        return Padding(
            padding: _edge,
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final card in cards)
                SizedBox(width: (w - 8 * (n - 1)) / n - .01, height: height, child: card)
            ]));
      })
    ]);
  }
}
