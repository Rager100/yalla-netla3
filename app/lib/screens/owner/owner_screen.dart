import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

/// Venue dashboard for restaurant/cafe staff (rows in `place_members`):
/// incoming bookings to confirm or decline, and basic venue details.
class OwnerScreen extends StatefulWidget {
  const OwnerScreen({super.key});

  @override
  State<OwnerScreen> createState() => _OwnerScreenState();
}

class _OwnerScreenState extends State<OwnerScreen> {
  String? _placeId;
  Future<List<(Booking, String)>>? _future;

  void _load() {
    final id = _placeId;
    if (id == null) return;
    setState(() => _future = repoOf(context).venueBookings(id));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final memberships = context.watch<AppState>().memberships;
    if (_placeId == null && memberships.isNotEmpty) {
      _placeId = memberships.first.placeId;
      _future = repoOf(context).venueBookings(_placeId!);
    }
  }

  Future<void> _setStatus(Booking b, BookingStatus s) async {
    try {
      await repoOf(context).setBookingStatus(b.id, s);
      HapticFeedback.mediumImpact();
      _load();
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final memberships = app.memberships;
    final id = _placeId;
    final place = id == null ? null : app.placeById(id);

    return Scaffold(
      body: LargeTitlePage(
        title: 'لوحة المطعم',
        background: AppColors.grouped,
        trailing: place == null
            ? null
            : Tappable(
                label: 'عدّل معلومات المكان',
                onTap: () => _editVenue(place),
                child: const SizedBox(
                  height: 44,
                  child: Center(child: Text('تعديل', style: TextStyle(fontSize: 17, color: AppColors.label))),
                ),
              ),
        onRefresh: () async {
          _load();
          await _future;
        },
        children: [
          if (memberships.isEmpty)
            const EmptyNote('حسابك مو مربوط بأي مكان.', icon: CupertinoIcons.building_2_fill)
          else ...[
            if (memberships.length > 1) ...[
              const SizedBox(height: 4),
              ChipsRow(children: [
                for (final m in memberships)
                  PillChip(
                    label: m.placeName,
                    active: m.placeId == _placeId,
                    onTap: () {
                      _placeId = m.placeId;
                      _load();
                    },
                  ),
              ]),
              const SizedBox(height: 12),
            ],
            if (place != null) _VenueCard(place: place),
            const SizedBox(height: 8),
            FutureBuilder<List<(Booking, String)>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Padding(padding: EdgeInsets.all(40), child: Center(child: CupertinoActivityIndicator()));
                }
                if (snap.hasError) return ErrorRetry(message: friendlyError(snap.error!), onRetry: _load);
                final list = snap.data ?? const [];
                final pending = list.where((e) => e.$1.status == BookingStatus.pending).length;
                final confirmed = list.where((e) => e.$1.status == BookingStatus.confirmed).length;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
                      child: Row(
                        children: [
                          Expanded(child: _Stat(value: '$pending', label: 'تنتظر تأكيدك')),
                          const SizedBox(width: 10),
                          Expanded(child: _Stat(value: '$confirmed', label: 'حجوزات مؤكدة')),
                          const SizedBox(width: 10),
                          Expanded(child: _Stat(value: place?.rating.toStringAsFixed(1) ?? '—', label: 'التقييم')),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    const SectionHeader('الحجوزات الجاية'),
                    const SizedBox(height: 10),
                    if (list.isEmpty)
                      const EmptyNote('ماكو حجوزات جاية.', icon: CupertinoIcons.calendar)
                    else
                      for (final (b, guest) in list)
                        _BookingCard(booking: b, guest: guest, onStatus: (s) => _setStatus(b, s)),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _editVenue(Place place) async {
    final open = TextEditingController(text: place.openUntil ?? '');
    final phone = TextEditingController(text: place.phone ?? '');
    final whatsapp = TextEditingController(text: place.whatsapp ?? '');
    final save = await showAppSheet<bool>(
      context,
      title: 'معلومات المكان',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FieldLabel('مفتوح لحد', top: 0),
          TextField(controller: open, decoration: const InputDecoration(hintText: '12 بالليل')),
          const FieldLabel('رقم الهاتف'),
          TextField(
            controller: phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: '07700000000'),
          ),
          const FieldLabel('واتساب (بدون +)'),
          TextField(
            controller: whatsapp,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: '9647700000000'),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('احفظ')),
        ],
      ),
    );
    if (save == true && mounted) {
      try {
        await repoOf(context).updateVenue(place.id, openUntil: open.text, phone: phone.text, whatsapp: whatsapp.text);
        if (mounted) {
          await context.read<AppState>().refreshPlaces();
          if (mounted) toast(context, 'انحفظت المعلومات');
        }
      } catch (e) {
        if (mounted) toastError(context, e);
      }
    }
    open.dispose();
    phone.dispose();
    whatsapp.dispose();
  }
}

class _VenueCard extends StatelessWidget {
  const _VenueCard({required this.place});
  final Place place;

  @override
  Widget build(BuildContext context) {
    final photos = place.photos;
    final open = place.openUntil;
    return Container(
      margin: const EdgeInsets.fromLTRB(Gap.pad, 0, Gap.pad, 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          PlaceImage(url: photos.isEmpty ? null : photos.first, fallback: place.color, width: 64, height: 64, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(place.name, style: Txt.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                RatingRow(value: place.rating, count: place.reviewCount),
                const SizedBox(height: 2),
                Text(open == null || open.isEmpty ? 'أضف ساعات الدوام من «تعديل»' : 'مفتوح لحد $open', style: Txt.footnote),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(14)),
      child: Column(
        children: [
          Text(value, style: Txt.title2),
          const SizedBox(height: 2),
          Text(label, style: Txt.caption, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking, required this.guest, required this.onStatus});

  final Booking booking;
  final String guest;
  final ValueChanged<BookingStatus> onStatus;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final note = b.note;
    return Container(
      margin: const EdgeInsets.fromLTRB(Gap.pad, 0, Gap.pad, 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Avatar(name: guest, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(guest, style: Txt.headline),
                    Text('${formatDate(b.date)} · ${formatTime12(b.time)} · ${b.people} أشخاص', style: Txt.footnote),
                  ],
                ),
              ),
              StatusPill(status: b.status),
            ],
          ),
          if (note != null && note.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.grouped, borderRadius: BorderRadius.circular(10)),
              child: Text('ملاحظة: $note', style: Txt.subhead),
            ),
          ],
          if (b.status == BookingStatus.pending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => onStatus(BookingStatus.confirmed),
                    child: const Text('أكّد'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                    ),
                    onPressed: () => onStatus(BookingStatus.cancelled),
                    child: const Text('اعتذر'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
