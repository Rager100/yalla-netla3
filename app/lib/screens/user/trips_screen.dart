import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';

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
  bool? _wasSignedIn;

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
    final signedIn = context.watch<AppState>().signedIn;
    if (_wasSignedIn != signedIn) {
      _wasSignedIn = signedIn;
      _data = signedIn ? _load() : null;
    }
  }

  Future<void> _newTrip() async {
    if (!await requireSignIn(context) || !mounted) return;
    final created = await showAppSheet<bool>(context, title: 'طلعة جديدة', builder: (_) => const _NewTripForm());
    if (created == true && mounted) {
      _reload();
      toast(context, 'انضافت الطلعة');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: FloatingActionButton.large(
          tooltip: 'طلعة جديدة',
          onPressed: _newTrip,
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.black,
          shape: const CircleBorder(),
          child: const Icon(Icons.add, size: 30),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            if (!app.signedIn) return;
            _reload();
            await _data;
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Gap.pad, 40, Gap.pad, 200),
            children: [
              const Text('طلعاتي', style: Txt.xl),
              const SizedBox(height: 24),
              if (!app.signedIn)
                const SignInPrompt(message: 'سجّل دخول حتى تخطط طلعاتك وتحفظ أماكنك المفضلة.')
              else
                FutureBuilder<_TripsData>(
                  future: _data,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
                    }
                    if (snap.hasError) return ErrorRetry(message: friendlyError(snap.error!), onRetry: _reload);
                    final d = snap.data;
                    if (d == null) return const SizedBox();
                    return _TripsBody(data: d, onChanged: _reload);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TripsBody extends StatelessWidget {
  const _TripsBody({required this.data, required this.onChanged});
  final _TripsData data;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final today = dateOnly(DateTime.now());
    final upcoming = data.trips.where((t) => !t.date.isBefore(today)).toList();
    final past = data.trips.where((t) => t.date.isBefore(today)).toList().reversed.toList();
    final favPlaces = app.places.where((p) => app.favorites.contains(p.id)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('الطلعات الجاية'),
        const SizedBox(height: 10),
        if (upcoming.isEmpty) const EmptyNote('ماكو طلعات جاية. سوّي وحدة من زر +'),
        for (final t in upcoming) _TripRow(trip: t, onDeleted: onChanged),
        const SizedBox(height: 24),
        const SectionTitle('قوائمي المحفوظة'),
        const SizedBox(height: 10),
        ListRow(
          leading: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: AppColors.heart, borderRadius: BorderRadius.circular(10)),
            child: const Icon(Icons.favorite, color: Colors.white),
          ),
          title: 'المفضلة',
          extra: favPlaces.isEmpty ? 'فارغة — دوس القلب بأي مكان' : countLabel(favPlaces.length),
          onTap: favPlaces.isEmpty ? null : () => _showPlaces(context, 'المفضلة', favPlaces),
        ),
        for (final l in data.lists)
          ListRow(
            leading: PlaceThumb(color: app.placeById(l.placeIds.isEmpty ? '' : l.placeIds.first)?.color ?? AppColors.surface3),
            title: l.name,
            extra: countLabel(l.placeIds.length),
            onTap: () => _showPlaces(context, l.name, l.placeIds.map(app.placeById).whereType<Place>().toList()),
            trailing: IconButton(
              tooltip: 'احذف القائمة',
              icon: const Icon(Icons.delete_outline, color: AppColors.textMuted),
              onPressed: () async {
                try {
                  await repoOf(context).deleteList(l.id);
                  onChanged();
                } catch (e) {
                  if (context.mounted) toastError(context, e);
                }
              },
            ),
          ),
        TextButton.icon(
          onPressed: () async {
            final ok = await showAppSheet<bool>(context, title: 'قائمة جديدة', builder: (_) => const _NewListForm());
            if (ok == true) onChanged();
          },
          icon: const Icon(Icons.add),
          label: const Text('قائمة جديدة'),
        ),
        if (past.isNotEmpty) ...[
          const SizedBox(height: 24),
          const SectionTitle('طلعات خلصت'),
          const SizedBox(height: 10),
          for (final t in past)
            Builder(builder: (context) {
              final first = t.placeIds.isEmpty ? null : app.placeById(t.placeIds.first);
              final done = first == null || data.reviewedPlaceIds.contains(first.id);
              return ListRow(
                leading: PlaceThumb(color: first?.color ?? AppColors.surface3),
                title: t.title,
                extra: '${formatDate(t.date, withDay: false)} · ${done ? 'قيّمت المكان ✓' : 'قيّم المكان وخذ ${Points.review} نقطة'}',
                onTap: first == null
                    ? null
                    : () async {
                        if (done) {
                          context.push('/place/${first.id}');
                          return;
                        }
                        final pts = await showReviewSheet(context, placeId: first.id);
                        if (pts != null && context.mounted) {
                          toast(context, 'شكراً! ربحت $pts نقطة 🎉');
                          onChanged();
                        }
                      },
              );
            }),
        ],
      ],
    );
  }

  void _showPlaces(BuildContext context, String title, List<Place> places) {
    showAppSheet<void>(
      context,
      title: title,
      builder: (ctx) => Column(
        children: [
          for (final p in places)
            ListRow(
              leading: PlaceThumb(color: p.color, size: 48),
              title: p.name,
              extra: '${p.typeLabel} · ${p.area}',
              onTap: () {
                Navigator.of(ctx).pop();
                context.push('/place/${p.id}');
              },
            ),
        ],
      ),
    );
  }
}

class _TripRow extends StatelessWidget {
  const _TripRow({required this.trip, required this.onDeleted});
  final Trip trip;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final places = trip.placeIds.map(app.placeById).whereType<Place>().toList();
    return ListRow(
      leading: PlaceThumb(color: places.isEmpty ? AppColors.surface3 : places.first.color),
      title: trip.title,
      subtitle: '${formatDate(trip.date)} · ${countLabel(places.length)}',
      extra: places.map((p) => p.name).join(' ← '),
      onTap: places.isEmpty ? null : () => context.push('/place/${places.first.id}'),
      trailing: IconButton(
        tooltip: 'احذف ${trip.title}',
        icon: const Icon(Icons.delete_outline, color: AppColors.textMuted),
        onPressed: () async {
          final yes = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('تحذف الطلعة؟'),
              content: Text(trip.title),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لا')),
                TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('احذف')),
              ],
            ),
          );
          if (yes != true || !context.mounted) return;
          try {
            await repoOf(context).deleteTrip(trip.id);
            onDeleted();
          } catch (e) {
            if (context.mounted) toastError(context, e);
          }
        },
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
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: AppColors.surface2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: on ? AppColors.accent : AppColors.border),
                ),
                child: ListTile(
                  onTap: () => onChanged(on ? (List.of(selected)..remove(p.id)) : [...selected, p.id]),
                  leading: CircleAvatar(
                    radius: 13,
                    backgroundColor: on ? AppColors.accent : Colors.transparent,
                    foregroundColor: Colors.black,
                    child: on
                        ? Text('${idx + 1}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))
                        : Container(
                            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.borderStrong, width: 1.5)),
                          ),
                  ),
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  trailing: Text(p.area, style: Txt.xs),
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

  @override
  Widget build(BuildContext context) {
    final valid = _title.text.trim().isNotEmpty && _stops.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _title,
          maxLength: 80,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'اسم الطلعة', hintText: 'مثلاً: طلعة الخميس ويا الربع'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.calendar_today_outlined, color: AppColors.accent),
          title: Text(formatDate(_date)),
          trailing: const Text('غيّر', style: TextStyle(color: AppColors.accent)),
          onTap: () async {
            final now = DateTime.now();
            final d = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: dateOnly(now),
              lastDate: now.add(const Duration(days: 365)),
            );
            if (d != null) setState(() => _date = d);
          },
        ),
        const SizedBox(height: 8),
        Text('الأماكن بالترتيب (${_stops.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        _OrderedPlacePicker(selected: _stops, onChanged: (v) => setState(() => _stops = v)),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: !valid || _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  try {
                    await repoOf(context).createTrip(_title.text, _date, _stops);
                    if (context.mounted) Navigator.of(context).pop(true);
                  } catch (e) {
                    if (context.mounted) {
                      setState(() => _busy = false);
                      toastError(context, e);
                    }
                  }
                },
          child: const Text('احفظ الطلعة'),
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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
          maxLength: 60,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(labelText: 'اسم القائمة', hintText: 'مثلاً: كافيهات للدراسة'),
        ),
        _OrderedPlacePicker(selected: _places, onChanged: (v) => setState(() => _places = v)),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _name.text.trim().isEmpty || _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  try {
                    await repoOf(context).createList(_name.text, _places);
                    if (context.mounted) Navigator.of(context).pop(true);
                  } catch (e) {
                    if (context.mounted) {
                      setState(() => _busy = false);
                      toastError(context, e);
                    }
                  }
                },
          child: const Text('احفظ القائمة'),
        ),
      ],
    );
  }
}
