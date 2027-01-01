part of 'explore_screen.dart';

// Edit mode on the home page: every row gets a bar to rename, move, hide and fill it.

String _rowName(String id) => switch (id) {
      'plans' => isEn ? 'Tonight’s plan' : 'خطة الليلة',
      'nearby' => isEn ? 'Places in the area' : 'أماكن بالمنطقة',
      'banners' => isEn ? 'Banners' : 'البانرات',
      'events' => isEn ? 'Events' : 'الفعاليات',
      'moods' => isEn ? 'Moods' : 'على مزاجك',
      'offers' => isEn ? 'Offers' : 'العروض',
      'top' => isEn ? 'Places to try' : 'أماكن تستاهل',
      'areas' => isEn ? 'Areas' : 'المناطق',
      'recent' => isEn ? 'Recently viewed' : 'شافها مؤخراً',
      'ask' => isEn ? 'Ask Outly' : 'اسأل Outly',
      _ => isEn ? 'My row' : 'صف من عندك',
    };

/// Every row of the home page in its order, also the ones never saved before.
List<Map<String, dynamic>> homeSections(Map settings) {
  final seen = <String>{};
  return [
    for (final r in [
      ..._items(settings['sections']),
      for (final id in HomeLayout.defaults) {'id': id, 'visible': true}
    ])
      if (r['id'] is String && seen.add(r['id'] as String)) Map<String, dynamic>.from(r)
  ];
}

/// Saves a change to the rows, whatever else changed on the server meanwhile.
Future<void> _saveRows(BuildContext context, void Function(List<Map<String, dynamic>> rows) change) =>
    _saveHome(context, (s) {
      final rows = homeSections(s);
      change(rows);
      s['sections'] = rows;
    });

Future<void> _saveHome(BuildContext context, void Function(Map<String, dynamic>) change) async {
  try {
    await context.read<AppState>().saveSettings(change);
  } catch (e) {
    if (context.mounted) toastError(context, e);
  }
}

class _RowBar extends StatefulWidget {
  const _RowBar({super.key, required this.row, required this.first, required this.last});
  final HomeRow row;
  final bool first, last;
  @override
  State<_RowBar> createState() => _RowBarState();
}

class _RowBarState extends State<_RowBar> {
  bool _busy = false;

  Future<void> _do(void Function(List<Map<String, dynamic>> rows, int i) change) async {
    if (_busy) return;
    setState(() => _busy = true);
    await _saveRows(context, (rows) {
      final i = rows.indexWhere((r) => r['id'] == widget.row.id);
      if (i >= 0) change(rows, i);
    });
    if (mounted) setState(() => _busy = false);
  }

  void _move(int by) => _do((rows, i) {
        final to = (i + by).clamp(0, rows.length - 1);
        rows.insert(to, rows.removeAt(i));
      });

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final name = row.title ?? _rowName(row.id);
    Widget button(IconData icon, String label, VoidCallback? onTap) => IconButton(
        tooltip: '$label: $name',
        icon: Icon(icon, size: 19),
        color: editInk,
        disabledColor: editInk.withValues(alpha: .3),
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        padding: EdgeInsets.zero,
        onPressed: _busy ? null : onTap);
    return Container(
        margin: const EdgeInsets.fromLTRB(14, 16, 14, 0),
        padding: const EdgeInsetsDirectional.only(start: 12),
        decoration: BoxDecoration(
            color: row.visible ? editLime : const Color(0xffdfe2ea), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Expanded(
              child: Text(row.visible ? name : (isEn ? '$name · hidden' : '$name · مخفي'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: editInk, fontSize: 13.5, fontWeight: FontWeight.w700))),
          button(AppIcons.pencil, isEn ? 'Edit' : 'عدّل', () => _editRow(context, row)),
          button(Icons.arrow_upward, isEn ? 'Move up' : 'لفوك', widget.first ? null : () => _move(-1)),
          button(Icons.arrow_downward, isEn ? 'Move down' : 'لجوه', widget.last ? null : () => _move(1)),
          button(row.visible ? AppIcons.eye : AppIcons.eye_slash,
              row.visible ? (isEn ? 'Hide' : 'اخفيه') : (isEn ? 'Show' : 'أظهره'),
              () => _do((rows, i) => rows[i]['visible'] = !row.visible)),
        ]));
  }
}

/// The buttons at the end of the home page while editing.
class _HomeTools extends StatelessWidget {
  const _HomeTools();
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 0),
      child: Wrap(spacing: 8, children: [
        EditPill(
            isEn ? 'New row' : 'صف جديد',
            () => _editRow(
                context, HomeRow('custom-${DateTime.now().millisecondsSinceEpoch}', null, 0, const [], const {})),
            icon: AppIcons.plus),
        EditPill(isEn ? 'New place' : 'مكان جديد', () => context.go('/account/management'), icon: AppIcons.plus),
        EditPill(isEn ? 'Hidden places' : 'الأماكن المخفية', () => showHiddenPlaces(context),
            icon: AppIcons.eye_slash),
        EditTexts('home.', label: isEn ? 'Button texts' : 'نصوص الأزرار'),
      ]));
}

/// The headline and the hint in the search bar.
Future<void> _editTop(BuildContext context) async {
  if (!await freshSettings(context) || !context.mounted) return;
  final s = context.read<AppState>().homeSettings;
  String? saved(String key) => s[key] is String && (s[key] as String).trim().isNotEmpty ? s[key] as String : null;
  TextEntry entry(String key, String label, String ar, String en) =>
      TextEntry(label, ar, en, ar: saved(key), en: saved('${key}_en'), max: 60);
  final title = entry('headline', isEn ? 'Headline' : 'العنوان', 'وين نطلع الليلة؟', 'Where to tonight?');
  final hint = entry('searchHint', isEn ? 'Search hint' : 'عبارة البحث', 'دوّر على مكان أو فعالية', 'Find a place or event');
  await editTextEntries(context, isEn ? 'Top of the home page' : 'أعلى الرئيسية', [title, hint], (s) {
    for (final (key, e) in [('headline', title), ('searchHint', hint)]) {
      s[key] = e.arText;
      s['${key}_en'] = e.enText;
    }
  });
}

Future<void> _editRow(BuildContext context, HomeRow row) async {
  if (!await freshSettings(context) || !context.mounted) return;
  final saved = HomeLayout(context.read<AppState>().homeSettings, all: true)
          .rows
          .where((r) => r.id == row.id)
          .firstOrNull ??
      row;
  await showAppSheet<bool>(context, title: saved.title ?? _rowName(row.id), builder: (_) => _RowForm(saved));
}

class _RowForm extends StatefulWidget {
  const _RowForm(this.row);
  final HomeRow row;
  @override
  State<_RowForm> createState() => _RowFormState();
}

class _RowFormState extends State<_RowForm> {
  late final HomeRow row = widget.row;
  late final _title = TextEntry(isEn ? 'Title' : 'العنوان', '', '',
      ar: row.raw['title'] as String? ?? '', en: row.raw['title_en'] as String? ?? '', max: 60);
  late int _columns = row.columns;
  late final List<Map<String, dynamic>> _cards = [for (final c in row.cards) Map<String, dynamic>.from(c)];

  bool get _custom => row.id.startsWith('custom-');

  /// These two are filled by each guest's own visits, or open the assistant.
  bool get _takesCards => row.id != 'recent' && row.id != 'ask';

  @override
  void dispose() {
    _title.ar.dispose();
    _title.en.dispose();
    super.dispose();
  }

  Future<void> _card(int? index) async {
    Map<String, dynamic>? start = index == null ? null : _cards[index];
    if (start == null) {
      final p = await pickPlace(context);
      if (p == null || !mounted) return;
      start = {'place_id': p.id};
    }
    final edited = await showAppSheet<Map<String, dynamic>>(context,
        title: isEn ? 'Card' : 'البطاقة', builder: (_) => _CardForm(start!));
    if (edited == null || !mounted) return;
    setState(() => index == null ? _cards.add(edited) : _cards[index] = edited);
  }

  Future<void> _save({bool delete = false}) => context.read<AppState>().saveSettings((s) {
        final rows = homeSections(s);
        var i = rows.indexWhere((r) => r['id'] == row.id);
        if (delete) {
          if (i >= 0) rows.removeAt(i);
        } else {
          if (i < 0) {
            rows.add({'id': row.id, 'visible': true});
            i = rows.length - 1;
          }
          final r = rows[i];
          void put(String key, Object? value) => value == null ? r.remove(key) : r[key] = value;
          put('title', _title.arText);
          put('title_en', _title.enText);
          put('columns', _columns == 0 ? null : _columns);
          if (row.id == 'banners') {
            s['banners'] = _cards;
          } else if (_takesCards) {
            put('cards', _cards.isEmpty ? null : _cards);
          }
        }
        s['sections'] = rows;
      });

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FieldLabel(_title.label, top: 0),
      LanguageFields(_title),
      const SizedBox(height: 4),
      Text(isEn ? 'Leave empty for the usual title.' : 'اتركه فارغ حتى يبقى العنوان الأصلي.', style: Txt.footnote),
      if (_takesCards) ...[
        FieldLabel(isEn ? 'Cards' : 'البطاقات'),
        if (_cards.isEmpty)
          Text(
              _custom || row.id == 'banners'
                  ? (isEn ? 'Add a card so the row appears.' : 'ضيف بطاقة حتى يطلع الصف.')
                  : (isEn
                      ? 'Outly chooses by itself. Add cards to choose them yourself.'
                      : 'هسه التطبيق يختار وحده. ضيف بطاقات إذا تريد تختارها إنت.'),
              style: Txt.secondary),
        for (final (i, c) in _cards.indexed)
          Builder(builder: (context) {
            final p = app.placeById('${c['place_id']}');
            final name = _text(c, 'title') ?? p?.name ?? (isEn ? 'Hidden place' : 'مكان مخفي');
            return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  Expanded(
                      child: Tappable(
                          label: isEn ? 'Edit $name' : 'عدّل $name',
                          onTap: () => _card(i),
                          child: Row(children: [
                            PlaceImage(
                                url: c['image'] as String? ?? p?.photos.firstOrNull,
                                fallback: p?.color,
                                width: 46,
                                height: 46,
                                radius: 10),
                            const SizedBox(width: 10),
                            Expanded(
                                child: Text(name, style: Txt.callout, maxLines: 2, overflow: TextOverflow.ellipsis)),
                            Icon(AppIcons.pencil, size: 18, color: AppColors.accentInk),
                          ]))),
                  IconButton(
                      tooltip: isEn ? 'Move up $name' : 'قدّم $name',
                      icon: const Icon(Icons.arrow_upward, size: 19),
                      onPressed:
                          i == 0 ? null : () => setState(() => _cards.insert(i - 1, _cards.removeAt(i)))),
                  IconButton(
                      tooltip: isEn ? 'Remove $name' : 'شيل $name',
                      icon: Icon(AppIcons.trash, size: 19, color: AppColors.danger),
                      onPressed: () => setState(() => _cards.removeAt(i))),
                ]));
          }),
        const SizedBox(height: 10),
        OutlinedButton.icon(
            onPressed: () => _card(null),
            icon: const Icon(AppIcons.plus, size: 16),
            label: Text(isEn ? 'Add a card' : 'ضيف بطاقة')),
        if (_cards.isNotEmpty) ...[
          FieldLabel(isEn ? 'Layout' : 'شكل الصف'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (n, label) in [
              (0, isEn ? 'Swipe' : 'ينسحب'),
              (1, isEn ? 'One' : 'وحدة'),
              (2, isEn ? 'Two' : 'ثنتين'),
              (3, isEn ? 'Three' : 'ثلاثة'),
              (4, isEn ? 'Four' : 'أربعة')
            ])
              PillChip(label: label, active: _columns == n, onTap: () => setState(() => _columns = n))
          ]),
        ],
      ],
      const SizedBox(height: 20),
      SaveButton(_save),
      if (_custom && row.raw.isNotEmpty) ...[
        const SizedBox(height: 8),
        TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () async {
              if (!await confirmDestructive(context,
                  title: isEn ? 'Delete this row?' : 'تحذف هذا الصف؟', action: isEn ? 'Delete' : 'احذفه')) return;
              try {
                await _save(delete: true);
                if (context.mounted) Navigator.pop(context, true);
              } catch (e) {
                if (context.mounted) toastError(context, e);
              }
            },
            child: Text(isEn ? 'Delete row' : 'احذف الصف')),
      ],
    ]);
  }
}

/// One card: its texts, its picture, and the stops when it is an evening plan.
class _CardForm extends StatefulWidget {
  const _CardForm(this.card);
  final Map<String, dynamic> card;
  @override
  State<_CardForm> createState() => _CardFormState();
}

class _CardFormState extends State<_CardForm> {
  TextEntry _entry(String key, String label) => TextEntry(label, '', '',
      ar: widget.card[key] as String? ?? '', en: widget.card['${key}_en'] as String? ?? '', max: 80);
  late final _texts = {
    'title': _entry('title', isEn ? 'Title' : 'العنوان'),
    'subtitle': _entry('subtitle', isEn ? 'Line under it' : 'السطر تحته'),
    'action': _entry('action', isEn ? 'Button' : 'كلمة الزر'),
  };
  late String? _image = widget.card['image'] as String?;
  bool _uploading = false;
  late final List<({String id, TextEditingController note, String? time})> _stops = [
    for (final s in _items(widget.card['stops']).isNotEmpty
        ? _items(widget.card['stops'])
        : [
            for (final k in ['place_id', 'second'])
              if (widget.card[k] is String) {'place_id': widget.card[k]}
          ])
      if (s['place_id'] is String)
        (
          id: s['place_id'] as String,
          note: TextEditingController(text: s['note'] as String? ?? ''),
          time: s['time'] as String?
        )
  ];

  @override
  void dispose() {
    for (final e in _texts.values) {
      e.ar.dispose();
      e.en.dispose();
    }
    for (final s in _stops) {
      s.note.dispose();
    }
    super.dispose();
  }

  Future<void> _picture() async {
    setState(() => _uploading = true);
    try {
      final png = await pickPicture();
      if (png == null || !mounted) return;
      final url = await repoOf(context).uploadPicture(png);
      if (mounted) setState(() => _image = url);
    } on FormatException {
      if (mounted) toast(context, isEn ? 'Choose a valid photo under 10 MB.' : 'اختار صورة صالحة أقل من ١٠ ميگابايت.');
    } catch (e) {
      if (mounted) toastError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _time(int i) async {
    final parts = (_stops[i].time ?? '20:00').split(':');
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])));
    if (t == null || !mounted) return;
    final s = _stops[i];
    setState(() => _stops[i] = (
          id: s.id,
          note: s.note,
          time: '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}'
        ));
  }

  void _done() {
    final card = {...widget.card};
    void put(String key, Object? value) => value == null ? card.remove(key) : card[key] = value;
    for (final MapEntry(:key, value: e) in _texts.entries) {
      put(key, e.arText);
      put('${key}_en', e.enText);
    }
    put('image', _image);
    // The first two stops also in the old fields, for apps released before plans had stops.
    put('place_id', _stops.firstOrNull?.id);
    put('second', _stops.length > 1 ? _stops[1].id : null);
    final plan = _stops.length > 1 || _stops.any((s) => s.time != null || s.note.text.trim().isNotEmpty);
    put(
        'stops',
        !plan
            ? null
            : [
                for (final s in _stops)
                  {
                    'place_id': s.id,
                    if (s.time != null) 'time': s.time,
                    if (s.note.text.trim().isNotEmpty) 'note': s.note.text.trim()
                  }
              ]);
    Navigator.pop(context, card);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, e) in _texts.values.indexed) ...[
        FieldLabel(e.label, top: i == 0 ? 0 : 14),
        LanguageFields(e),
      ],
      FieldLabel(isEn ? 'Picture' : 'الصورة'),
      Row(children: [
        PlaceImage(
            url: _image ?? (_stops.isEmpty ? null : app.placeById(_stops.first.id)?.photos.firstOrNull),
            width: 92,
            height: 64,
            radius: 12),
        const SizedBox(width: 10),
        Expanded(
            child: OutlinedButton(
                onPressed: _uploading ? null : _picture,
                child: Text(_uploading ? tr('جاري الحفظ…') : (isEn ? 'Choose a picture' : 'اختار صورة')))),
        if (_image != null)
          IconButton(
              tooltip: isEn ? 'Use the place’s own photo' : 'رجّع صورة المكان',
              icon: Icon(AppIcons.trash, size: 19, color: AppColors.danger),
              onPressed: () => setState(() => _image = null)),
      ]),
      FieldLabel(isEn ? 'Places on this card' : 'أماكن البطاقة'),
      Text(
          isEn
              ? 'One place opens its page. Two or more become an evening plan.'
              : 'مكان واحد يفتح صفحته. ثنين أو أكثر تصير خطة طلعة.',
          style: Txt.footnote),
      for (final (i, s) in _stops.indexed)
        Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                    child: Text('${i + 1}. ${app.placeById(s.id)?.name ?? (isEn ? 'Hidden place' : 'مكان مخفي')}',
                        style: Txt.callout)),
                TextButton(
                    onPressed: () => _time(i),
                    child: Text(s.time == null ? (isEn ? 'Time' : 'الوقت') : formatTime12(s.time!))),
                IconButton(
                    tooltip: isEn ? 'Remove' : 'شيله',
                    icon: Icon(AppIcons.trash, size: 19, color: AppColors.danger),
                    onPressed: () => setState(() => _stops.removeAt(i).note.dispose())),
              ]),
              TextField(
                  controller: s.note,
                  maxLength: 100,
                  decoration: InputDecoration(
                      counterText: '', hintText: isEn ? 'Note (optional)' : 'ملاحظة (اختياري)')),
            ])),
      const SizedBox(height: 10),
      OutlinedButton.icon(
          onPressed: () async {
            final p = await pickPlace(context, without: {for (final s in _stops) s.id});
            if (p != null && mounted) {
              setState(() => _stops.add((id: p.id, note: TextEditingController(), time: null)));
            }
          },
          icon: const Icon(AppIcons.plus, size: 16),
          label: Text(isEn ? 'Add a place' : 'ضيف مكان')),
      const SizedBox(height: 20),
      FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
          // A banner may be a picture alone; every other card needs its place.
          onPressed: _uploading || (_stops.isEmpty && _image == null) ? null : _done,
          child: Text(isEn ? 'Done' : 'تمام')),
    ]);
  }
}
