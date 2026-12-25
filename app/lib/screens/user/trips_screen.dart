import 'package:yalla_netla3/widgets/glass_surface.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

class TripsScreen extends StatefulWidget {
  const TripsScreen({super.key});

  @override
  State<TripsScreen> createState() => _TripsScreenState();
}

class _TripsData {
  const _TripsData(this.trips, this.lists, this.reviewedPlaceIds);
  final List<Trip> trips;
  final List<SavedList> lists;
  final Set<String> reviewedPlaceIds;
}

class _TripsScreenState extends State<TripsScreen> {
  Future<_TripsData>? _data;
  String? _viewer;

  Future<_TripsData> _load() async {
    final repo = repoOf(context);
    final results = await Future.wait([repo.trips(), repo.savedLists(), repo.myReviews()]);
    return _TripsData(
      results[0] as List<Trip>,
      results[1] as List<SavedList>,
      (results[2] as List<Review>).map((r) => r.placeId).toSet(),
    );
  }

  void _reload() => setState(() => _data = _load());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reload when the user signs in or out.
    final viewer = context.watch<AppState>().viewerId;
    if (_viewer != viewer) {
      _viewer = viewer;
      _data = viewer != null ? _load() : null;
    }
  }

  Future<void> _newTrip() async {
    if (!await requireSignIn(context) || !mounted) return;
    final created = await showAppSheet<bool>(context, title: tr('طلعة جديدة'), builder: (_) => const _NewTripForm());
    if (created == true && mounted) {
      _reload();
      toast(context, tr('انضافت الطلعة'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return InlinePage(
      title: isEn ? 'Saved places & trips' : 'المحفوظات والطلعات',
      previousTitle: tr('حسابي'),
      trailing: GlassIconButton(
        symbol: 'plus',
        fallback: AppIcons.plus,
        label: tr('طلعة جديدة'),
        onPressed: _newTrip,
      ),
      onRefresh: app.signedIn
          ? () async {
              _reload();
              await _data;
            }
          : null,
      children: [
        const SizedBox(height: 8),
        if (!app.signedIn)
          SignInPrompt(title: tr('خطط طلعاتك'), message: tr('سجّل دخول حتى تخطط طلعاتك ويا الربع وتحفظ أماكنك المفضلة.'))
        else
          FutureBuilder<_TripsData>(
            key: ValueKey(_viewer),
            future: _data,
            builder: (context, snap) {
              if (!snap.hasData && snap.connectionState == ConnectionState.waiting) {
                return const Padding(padding: EdgeInsets.all(60), child: Center(child: CupertinoActivityIndicator(radius: 14)));
              }
              if (snap.hasError) return ErrorRetry(message: friendlyError(snap.error!), onRetry: _reload);
              final d = snap.data;
              if (d == null) return const SizedBox();
              return _TripsBody(data: d, onChanged: _reload, onNewTrip: _newTrip);
            },
          ),
      ],
    );
  }
}

void _showPlaces(BuildContext context, String title, List<Place> places, {bool numbered = false}) {
  showAppSheet<void>(
    context,
    title: title,
    builder: (ctx) => Column(
      children: [
        if (places.isEmpty) EmptyNote(tr('ماكو أماكن هنا بعد.')),
        for (var i = 0; i < places.length; i++)
          PlaceRow(
            place: places[i],
            rank: numbered ? i + 1 : null,
            padding: const EdgeInsets.symmetric(vertical: 8),
            onTap: () {
              Navigator.of(ctx).pop();
              context.push('/place/${places[i].id}');
            },
          ),
      ],
    ),
  );
}

class _TripsBody extends StatelessWidget {
  const _TripsBody({required this.data, required this.onChanged, required this.onNewTrip});
  final _TripsData data;
  final VoidCallback onChanged;
  final VoidCallback onNewTrip;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final today = dateOnly(DateTime.now());
    final upcoming = data.trips.where((t) => !t.date.isBefore(today)).toList()..sort((a, b) => a.date.compareTo(b.date));
    final past = data.trips.where((t) => t.date.isBefore(today)).toList()..sort((a, b) => b.date.compareTo(a.date));
    final favPlaces = app.places.where((p) => app.favorites.contains(p.id)).toList();

    final tiles = <Widget>[
      _SaveTile(
        title: tr('المفضلة'),
        places: favPlaces,
        favorites: true,
        onTap: () => _showPlaces(context, tr('المفضلة'), favPlaces),
      ),
      for (final l in data.lists)
        _SaveTile(
          title: l.name,
          places: l.placeIds.map(app.placeById).whereType<Place>().toList(),
          onTap: () => _showPlaces(context, l.name, l.placeIds.map(app.placeById).whereType<Place>().toList()),
          onDelete: () async {
            if (!await confirmDestructive(context, title: trf('تحذف «{0}»؟', [(l.name)]), action: tr('احذف القائمة'))) return;
            if (!context.mounted) return;
            try {
              await repoOf(context).deleteList(l.id);
              onChanged();
            } catch (e) {
              if (context.mounted) toastError(context, e);
            }
          },
        ),
      _NewListTile(onCreated: onChanged),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(tr('الطلعات الجاية')),
        const SizedBox(height: 12),
        if (upcoming.isEmpty)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: Gap.pad),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(24)),
            child: Stack(
              children: [
                const Positioned.fill(child: BrandPattern(color: Colors.white, opacity: 0.15, flip: true)),
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(AppIcons.calendar_badge_plus, size: 30, color: Colors.white),
                      const SizedBox(height: 10),
                      Text(tr('ماكو طلعات جاية'), style: Txt.title1.copyWith(color: Colors.white)),
                      const SizedBox(height: 2),
                      Text(tr('اختار أماكن بالترتيب وخلّي الخطة جاهزة قبل لا تطلعون.'),
                          style: TextStyle(fontSize: 15, height: 1.4, color: Color(0xD9FFFFFF))),
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.accent),
                        onPressed: onNewTrip,
                        child: Text(tr('خطط طلعة')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        for (final t in upcoming)
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.pad, 0, Gap.pad, 14),
            child: _TripCard(trip: t, onDeleted: onChanged),
          ),
        const SizedBox(height: 22),
        SectionHeader(tr('المحفوظات')),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
          child: Column(
            children: [
              for (var i = 0; i < tiles.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: tiles[i]),
                      const SizedBox(width: 14),
                      Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox()),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (past.isNotEmpty) ...[
          const SizedBox(height: 14),
          SectionHeader(tr('طلعات خلصت')),
          const SizedBox(height: 6),
          for (final t in past) _PastTripRow(trip: t, reviewed: data.reviewedPlaceIds, onReviewed: onChanged),
        ],
      ],
    );
  }
}

String _countdown(DateTime d) {
  final days = dateOnly(d).difference(dateOnly(DateTime.now())).inDays;
  if (days <= 0) return tr('اليوم');
  if (days == 1) return tr('باچر');
  if (days == 2) return tr('بعد يومين');
  if (days <= 10) return trf('بعد {0} أيام', [days]);
  return trf('بعد {0} يوم', [days]);
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.trip, required this.onDeleted});
  final Trip trip;
  final VoidCallback onDeleted;

  Future<void> _delete(BuildContext context) async {
    if (!await confirmDestructive(context, title: trf('تحذف «{0}»؟', [(trip.title)]), action: tr('احذف الطلعة'))) return;
    if (!context.mounted) return;
    try {
      await repoOf(context).deleteTrip(trip.id);
      onDeleted();
    } catch (e) {
      if (context.mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final stops = trip.placeIds.map(app.placeById).whereType<Place>().toList();
    final covers = stops.take(3).toList();

    return Tappable(
      label: trf('{0}، {1}، {2}', [(trip.title), (formatDate(trip.date)), (countLabel(stops.length))]),
      onTap: () => _showPlaces(context, trip.title, stops, numbered: true),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: glassBox(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 150,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (covers.isEmpty)
                    PlaceImage(url: null, fallback: AppColors.accent)
                  else
                    Row(
                      children: [
                        for (var i = 0; i < covers.length; i++) ...[
                          if (i > 0) const SizedBox(width: 2),
                          Expanded(
                            child: PlaceImage(
                              url: covers[i].photos.isEmpty ? null : covers[i].photos.first,
                              fallback: covers[i].color,
                            ),
                          ),
                        ],
                      ],
                    ),
                  PositionedDirectional(
                    top: 12,
                    start: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: .86),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.glassLine)),
                      child: Text(_countdown(trip.date), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                  ),
                  PositionedDirectional(
                    top: 2,
                    end: 2,
                    child: RoundIconButton(
                      icon: AppIcons.ellipsis,
                      label: trf('خيارات {0}', [(trip.title)]),
                      size: 32,
                      onTap: () => _delete(context),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(trip.title, style: Txt.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('${formatDate(trip.date)} · ${countLabel(stops.length)}', style: Txt.footnote),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < stops.length; i++)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: AppColors.label, shape: BoxShape.circle),
                              child: Text(
                                '${i + 1}',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.onLabel),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(stops[i].name, style: const TextStyle(fontSize: 14)),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Square photo collage tile for a saved list.
class _SaveTile extends StatelessWidget {
  const _SaveTile({required this.title, required this.places, required this.onTap, this.favorites = false, this.onDelete});

  final String title;
  final List<Place> places;
  final VoidCallback onTap;
  final bool favorites;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final photos = places.map((p) => (p.photos.isEmpty ? null : p.photos.first, p.color)).toList();
    final del = onDelete;

    Widget collage() {
      if (photos.isEmpty) {
        return DecoratedBox(
          decoration: glassBox(radius: 18, color: AppColors.glassTile, lifted: false),
          child: Center(
            child: Icon(
              favorites ? AppIcons.heart : AppIcons.bookmark,
              size: 34,
              color: AppColors.secondary,
            ),
          ),
        );
      }
      if (photos.length < 4) return PlaceImage(url: photos.first.$1, fallback: photos.first.$2);
      Widget cell(int i) => Expanded(child: PlaceImage(url: photos[i].$1, fallback: photos[i].$2));
      return Column(
        children: [
          Expanded(child: Row(children: [cell(0), const SizedBox(width: 2), cell(1)])),
          const SizedBox(height: 2),
          Expanded(child: Row(children: [cell(2), const SizedBox(width: 2), cell(3)])),
        ],
      );
    }

    return Tappable(
      label: trf('{0}، {1}', [title, (places.isEmpty ? tr('فارغة') : countLabel(places.length))]),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  collage(),
                  if (favorites && photos.isNotEmpty)
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: AppColors.surface,
                        child: Icon(AppIcons.heart_fill, size: 15, color: AppColors.heart),
                      ),
                    ),
                  if (del != null)
                    PositionedDirectional(
                      top: 0,
                      end: 0,
                      child: RoundIconButton(icon: AppIcons.ellipsis, label: trf('خيارات {0}', [title]), size: 30, onTap: del),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(title, style: Txt.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(places.isEmpty ? (favorites ? tr('دوس القلب بأي مكان') : tr('فارغة')) : countLabel(places.length), style: Txt.footnote),
        ],
      ),
    );
  }
}

class _NewListTile extends StatelessWidget {
  const _NewListTile({required this.onCreated});
  final VoidCallback onCreated;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: tr('قائمة جديدة'),
      onTap: () async {
        final ok = await showAppSheet<bool>(context, title: tr('قائمة جديدة'), builder: (_) => const _NewListForm());
        if (ok == true) onCreated();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border, width: 1.2),
              ),
              child: const Center(child: Icon(AppIcons.plus, size: 30)),
            ),
          ),
          const SizedBox(height: 8),
          Text(tr('قائمة جديدة'), style: Txt.headline),
          Text(tr('جمّع أماكن على كيفك'), style: Txt.footnote),
        ],
      ),
    );
  }
}

class _PastTripRow extends StatelessWidget {
  const _PastTripRow({required this.trip, required this.reviewed, required this.onReviewed});
  final Trip trip;
  final Set<String> reviewed;
  final VoidCallback onReviewed;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final first = trip.placeIds.isEmpty ? null : app.placeById(trip.placeIds.first);
    final photos = first?.photos ?? const <String>[];

    return Tappable(
      label: trf('{0}، {1}', [(trip.title), (formatDate(trip.date, withDay: false))]),
      onTap: first == null ? null : () => context.push('/place/${first.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.pad, vertical: 8),
        child: Row(
          children: [
            PlaceImage(url: photos.isEmpty ? null : photos.first, fallback: first?.color ?? AppColors.fill, width: 56, height: 56, radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(trip.title, style: Txt.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(formatDate(trip.date, withDay: false), style: Txt.footnote),
                ],
              ),
            ),
            if (first == null || reviewed.contains(first.id))
              Text(tr('قيّمت ✓'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.accentInk))
            else
              Tappable(
                label: trf('قيّم {0} واربح {1} نقطة', [(first.name), (Points.review)]),
                onTap: () async {
                  final pts = await showReviewSheet(context, placeId: first.id);
                  if (pts != null && context.mounted) {
                    toast(context, trf('شكراً! ربحت {0} نقطة', [pts]));
                    onReviewed();
                  }
                },
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(17)),
                  child: Text(
                    trf('قيّم {0}', [(plusPoints(Points.review))]),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.onAccent),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pick places in order; used by both the trip and list forms.
class _OrderedPlacePicker extends StatelessWidget {
  const _OrderedPlacePicker({required this.selected, required this.onChanged});
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    final places = context.watch<AppState>().places;
    return Column(
      children: [
        for (final p in places)
          Builder(builder: (_) {
            final idx = selected.indexOf(p.id);
            final on = idx >= 0;
            final photos = p.photos;
            return Tappable(
              label: on ? trf('{0}، رقم {1}', [(p.name), (idx + 1)]) : p.name,
              selected: on,
              onTap: () {
                HapticFeedback.selectionClick();
                onChanged(on ? (List.of(selected)..remove(p.id)) : [...selected, p.id]);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    PlaceImage(url: photos.isEmpty ? null : photos.first, fallback: p.color, width: 48, height: 48, radius: 10),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, style: Txt.name),
                          Text('${p.typeLabel} · ${p.area}', style: Txt.footnote),
                        ],
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: on ? AppColors.label : Colors.transparent,
                        border: Border.all(color: on ? AppColors.label : AppColors.border, width: 1.5),
                      ),
                      child: on
                          ? Text('${idx + 1}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.onLabel))
                          : null,
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _NewTripForm extends StatefulWidget {
  const _NewTripForm();

  @override
  State<_NewTripForm> createState() => _NewTripFormState();
}

class _NewTripFormState extends State<_NewTripForm> {
  final _title = TextEditingController();
  DateTime _date = dateOnly(DateTime.now());
  List<String> _stops = [];
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await repoOf(context).createTrip(_title.text, _date, _stops);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toastError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final valid = _title.text.trim().isNotEmpty && _stops.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(tr('اسم الطلعة'), top: 0),
        TextField(
          controller: _title,
          maxLength: 80,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: tr('مثلاً: طلعة الخميس ويا الربع')),
        ),
        FieldLabel(tr('اليوم'), top: 6),
        DayStrip(selected: _date, days: 30, onChanged: (d) => setState(() => _date = d)),
        FieldLabel(trf('الأماكن بالترتيب{0}', [(_stops.isEmpty ? '' : ' (${_stops.length})')])),
        Text(tr('دوس على الأماكن بالترتيب اللي راح تروحولها.'), style: Txt.footnote),
        const SizedBox(height: 6),
        _OrderedPlacePicker(selected: _stops, onChanged: (v) => setState(() => _stops = v)),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: !valid || _busy ? null : _save,
          child: _busy ? CupertinoActivityIndicator(color: AppColors.onLabel) : Text(tr('احفظ الطلعة')),
        ),
      ],
    );
  }
}

class _NewListForm extends StatefulWidget {
  const _NewListForm();

  @override
  State<_NewListForm> createState() => _NewListFormState();
}

class _NewListFormState extends State<_NewListForm> {
  final _name = TextEditingController();
  List<String> _places = [];
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await repoOf(context).createList(_name.text, _places);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toastError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(tr('اسم القائمة'), top: 0),
        TextField(
          controller: _name,
          maxLength: 60,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: tr('مثلاً: كافيهات للدراسة')),
        ),
        FieldLabel(tr('الأماكن'), top: 6),
        _OrderedPlacePicker(selected: _places, onChanged: (v) => setState(() => _places = v)),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _name.text.trim().isEmpty || _busy ? null : _save,
          child: _busy ? CupertinoActivityIndicator(color: AppColors.onLabel) : Text(tr('احفظ القائمة')),
        ),
      ],
    );
  }
}
