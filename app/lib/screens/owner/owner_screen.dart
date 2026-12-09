import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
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
      _load();
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final memberships = app.memberships;
    final place = _placeId == null ? null : app.placeById(_placeId!);

    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة المطعم'),
        actions: [
          if (place != null)
            IconButton(tooltip: 'معلومات المكان', icon: const Icon(Icons.edit_outlined), onPressed: () => _editVenue(place)),
        ],
      ),
      body: memberships.isEmpty
          ? const Center(child: Text('حسابك مو مربوط بأي مكان.'))
          : RefreshIndicator(
              onRefresh: () async {
                _load();
                await _future;
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Gap.pad, 8, Gap.pad, 24),
                children: [
                  if (memberships.length > 1)
                    ChipsRow(padding: 0, children: [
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
                  if (place != null) ...[
                    const SizedBox(height: 12),
                    Text(place.name, style: Txt.title),
                    Text('${place.rating.toStringAsFixed(1)} ★ · ${formatCount(place.reviewCount)} تقييم · مفتوح حتى ${place.openUntil ?? '—'}', style: Txt.small),
                  ],
                  const SizedBox(height: 20),
                  const SectionTitle('الحجوزات الجاية'),
                  const SizedBox(height: 10),
                  FutureBuilder<List<(Booking, String)>>(
                    future: _future,
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
                      }
                      if (snap.hasError) return ErrorRetry(message: friendlyError(snap.error!), onRetry: _load);
                      final list = snap.data ?? const [];
                      if (list.isEmpty) return const EmptyNote('ماكو حجوزات جاية.');
                      return Column(
                        children: [
                          for (final (b, guest) in list) _BookingCard(booking: b, guest: guest, onStatus: (s) => _setStatus(b, s)),
                        ],
                      );
                    },
                  ),
                ],
              ),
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
          TextField(controller: open, decoration: const InputDecoration(labelText: 'مفتوح حتى', hintText: '12 بالليل')),
          const SizedBox(height: 12),
          TextField(controller: phone, keyboardType: TextInputType.phone, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'رقم الهاتف')),
          const SizedBox(height: 12),
          TextField(
            controller: whatsapp,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'واتساب (بدون +)', hintText: '9647700000000'),
          ),
          const SizedBox(height: 16),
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

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking, required this.guest, required this.onStatus});

  final Booking booking;
  final String guest;
  final ValueChanged<BookingStatus> onStatus;

  @override
  Widget build(BuildContext context) {
    final b = booking;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        border: Border.all(color: b.status == BookingStatus.pending ? AppColors.gold : AppColors.border),
        borderRadius: BorderRadius.circular(Gap.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Avatar(name: guest),
              const SizedBox(width: 8),
              Expanded(child: Text(guest, style: Txt.strong)),
              Text(b.status.label, style: Txt.small),
            ],
          ),
          const SizedBox(height: 6),
          Text('${formatDate(b.date)} · ${b.time} · ${b.people} أشخاص', style: Txt.smallSoft),
          if (b.note != null) Text('ملاحظة: ${b.note}', style: Txt.small),
          if (b.status == BookingStatus.pending) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: FilledButton(onPressed: () => onStatus(BookingStatus.confirmed), child: const Text('أكّد'))),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger)),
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
