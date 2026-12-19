import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../l10n/tr.dart';
import '../../models/models.dart';
import '../../services/supabase_service.dart';
import '../../state/app_state.dart';
import '../../theme/yalla_theme.dart';
import '../../utils/logic.dart';
import '../../widgets/yalla_sheets.dart';
import '../../widgets/yalla_widgets.dart';
import 'venue_photos.dart';

Future<void> editVenue(BuildContext context, Place place) async {
  final saved = await showAppSheet<bool>(context,
      title: tr('معلومات المكان'), builder: (_) => _VenueForm(place: place));
  if (saved == true && context.mounted) {
    await context.read<AppState>().refreshPlaces();
    if (context.mounted) toast(context, tr('انحفظت المعلومات'));
  }
}

// ─────────────────────────────────────────────────────────────── venue info

const _openTimes = [
  '06:00',
  '08:00',
  '09:00',
  '10:00',
  '11:00',
  '12:00',
  '13:00',
  '14:00',
  '16:00',
  '17:00',
  '18:00'
];
const _closeTimes = ['22:00', '23:00', '00:00', '01:00', '02:00', '03:00', '04:00'];

class _VenueForm extends StatefulWidget {
  const _VenueForm({required this.place});
  final Place place;

  @override
  State<_VenueForm> createState() => _VenueFormState();
}

class _VenueFormState extends State<_VenueForm> {
  late String _open = widget.place.hours[baghdadNow().weekday]?.$1 ?? '12:00';
  late String _close = widget.place.hours[baghdadNow().weekday]?.$2 ?? '00:00';
  late final Set<Amenity> _amenities = {...widget.place.amenities};
  late final _wifi = TextEditingController(text: widget.place.wifiMbps?.toString() ?? '');
  late final _price = TextEditingController(text: widget.place.pricePerPerson?.toString() ?? '');
  late final _phone = TextEditingController(text: widget.place.phone ?? '');
  late final _whatsapp = TextEditingController(text: widget.place.whatsapp ?? '');
  bool _busy = false;
  bool _hoursChanged = false;
  List<VenuePhoto>? _photos;

  @override
  void dispose() {
    _wifi.dispose();
    _price.dispose();
    _phone.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await repoOf(context).updateVenue(
        widget.place.id,
        photos: _photos,
        hours: _hoursChanged ? {for (var d = 1; d <= 7; d++) d: (_open, _close)} : null,
        amenities: _amenities,
        wifiMbps: int.tryParse(_wifi.text.trim()) ?? 0,
        pricePerPerson: int.tryParse(_price.text.replaceAll(',', '').trim()) ?? 0,
        phone: _phone.text,
        whatsapp: _whatsapp.text,
      );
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
    final opens = {..._openTimes, _open}.toList()..sort();
    final closes = [..._closeTimes, if (!_closeTimes.contains(_close)) _close];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VenuePhotos(
          photos: _photos ?? widget.place.photos.map(VenuePhoto.existing).toList(),
          busy: _busy,
          onChanged: (items) => setState(() => _photos = items),
        ),
        if (_photos != null)
          Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(_busy
                      ? (isEn ? 'Saving…' : 'جاري الحفظ…')
                      : (isEn ? 'Save changes' : 'احفظ التغييرات')))),
        FieldLabel(tr('يفتح الساعة'), top: 0),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in opens)
            PillChip(
                label: clockWords(t),
                active: _open == t,
                onTap: () => setState(() {
                      _hoursChanged = true;
                      _open = t;
                    })),
        ]),
        FieldLabel(tr('يسد الساعة')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in closes)
            PillChip(
                label: clockWords(t),
                active: _close == t,
                onTap: () => setState(() {
                      _hoursChanged = true;
                      _close = t;
                    })),
        ]),
        const SizedBox(height: 6),
        Text(tr('نفس الساعات لكل أيام الأسبوع.'), style: Txt.footnote),
        FieldLabel(tr('الخدمات')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in Amenity.values)
            PillChip(
              label: a.label,
              icon: a.icon,
              active: _amenities.contains(a),
              onTap: () => setState(() => _amenities.contains(a) ? _amenities.remove(a) : _amenities.add(a)),
            ),
        ]),
        if (_amenities.contains(Amenity.wifi)) ...[
          FieldLabel(tr('سرعة الواي فاي (ميگا)')),
          TextField(controller: _wifi, keyboardType: TextInputType.number, textDirection: TextDirection.ltr),
        ],
        FieldLabel(tr('معدل صرف الشخص بالدينار')),
        TextField(
            controller: _price,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: '12500')),
        FieldLabel(tr('رقم الهاتف')),
        TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: '07700000000')),
        FieldLabel(tr('واتساب (بدون +)')),
        TextField(
            controller: _whatsapp,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: '9647700000000')),
        const SizedBox(height: 20),
        FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
            onPressed: _busy ? null : _save,
            child: Text(tr('احفظ'))),
      ],
    );
  }
}
