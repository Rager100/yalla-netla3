part of 'explore_screen.dart';

String? _copy(Object? value) => value is String && value.trim().isNotEmpty ? value.trim() : null;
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
  HomeLayout(Map config)
      : headline = _copy(config['headline']),
        searchHint = _copy(config['searchHint']) {
    final seen = <String>{};
    for (final r in [
      ..._items(config['sections']),
      for (final id in defaults) {'id': id}
    ]) {
      final id = _copy(r['id']);
      if (id == null ||
          (!defaults.contains(id) && !id.startsWith('custom-')) ||
          !seen.add(id) ||
          r['visible'] == false) continue;
      final cards = _items(id == 'banners' ? config['banners'] : r['cards']);
      final columns = r['columns'];
      rows.add(HomeRow(id, _copy(r['title']), columns is int ? columns.clamp(0, 4) : 0, cards));
    }
  }
}

class HomeRow {
  final String id;
  final String? title;
  final int columns;
  final List<Map> cards;
  HomeRow(this.id, this.title, this.columns, this.cards);
  String label(String fallback) => title ?? fallback;
}

class HomeCards extends StatelessWidget {
  final HomeRow row;
  const HomeCards({super.key, required this.row});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    // Editing individual venues keeps the same card, rating and save controls.
    if (row.columns == 0 && const {'plans', 'nearby', 'top'}.contains(row.id)) {
      final plans = row.id == 'plans';
      final simple = row.cards.every((c) => [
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
            .label(ranked ? (isEn ? 'Top rated' : 'الأعلى تقييماً') : (isEn ? 'In Baghdad' : 'أماكن ببغداد'));
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Heading(title, action: () => _showPlaces(context, title, places)),
          _Venues(key: ValueKey(row.id), places: places, ranked: ranked, manual: true),
        ]);
      }
    }
    final cards = <Widget>[];
    for (final c in row.cards) {
      if (c['active'] == false || c['visible'] == false) continue;
      final id = _copy(c['place_id']);
      final p = id == null ? null : app.placeById(id);
      if (p == null && (id != null || row.id != 'banners')) continue;
      final stop = _copy(c['second']);
      final second = stop == null ? null : app.placeById(stop);
      final next = c['second'] == null || c['second'] == '' || second?.id == p?.id ? null : second;
      final title = _copy(c['title']) ?? p?.name ?? '';
      final image = _copy(c['image']);
      final compact = row.columns >= 3;
      final subtitle = _copy(c['subtitle']) ??
          [if (p != null && title != p.name) p.name, if (next != null) next.name].join(' · ');
      cards.add(Material(
          color: p?.color ?? AppColors.accent,
          borderRadius: BorderRadius.circular(compact ? 14 : 22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
              onTap: p == null
                  ? null
                  : () {
                      if (next != null) {
                        _showPlaces(context, title, [p, next]);
                      } else {
                        context.push('/place/${p.id}');
                      }
                    },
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
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w900,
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
                                _copy(c['action']) ??
                                    (next != null
                                        ? (isEn ? 'View plan' : 'شوف الخطة')
                                        : (isEn ? 'View venue' : 'شوف المكان')),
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
