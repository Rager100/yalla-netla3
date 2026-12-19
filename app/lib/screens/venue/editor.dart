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

/// Full venue editor for its owner and for Outly admins: every listing field.
Future<void> editVenue(BuildContext context, Place place) async {
  final saved = await showAppSheet<bool>(context,
      title: tr('معلومات المكان'), builder: (_) => _VenueForm(place: place));
  if (saved == true && context.mounted) {
    await context.read<AppState>().refreshPlaces();
    if (context.mounted) toast(context, tr('انحفظت المعلومات'));
  }
}

/// Saturday first, the Iraqi week (Dart: Monday = 1 … Sunday = 7).
const _week = [6, 7, 1, 2, 3, 4, 5];

String _dayName(int weekday) => weekdayName(DateTime(2024, 1, weekday)); // 1 Jan 2024 was a Monday

class _VenueForm extends StatefulWidget {
  const _VenueForm({required this.place});
  final Place place;

  @override
  State<_VenueForm> createState() => _VenueFormState();
}

class _VenueFormState extends State<_VenueForm> {
  late final Place p = widget.place;
  late final _name = TextEditingController(text: p.name);
  late final _area = TextEditingController(text: p.area);
  late final _type = TextEditingController(text: p.typeLabel);
  late final _tags = TextEditingController(text: p.tags.join('، '));
  late final _lat = TextEditingController(text: p.lat?.toString() ?? '');
  late final _lng = TextEditingController(text: p.lng?.toString() ?? '');
  late final _wifi = TextEditingController(text: p.wifiMbps?.toString() ?? '');
  late final _price = TextEditingController(text: p.pricePerPerson?.toString() ?? '');
  late final _phone = TextEditingController(text: p.phone ?? '');
  late final _whatsapp = TextEditingController(text: p.whatsapp ?? '');
  late PlaceCategory _category = p.category;
  late int _priceLevel = p.priceLevel.clamp(1, 3);
  late final Set<Mood> _moods = {...p.moods};
  late final Set<Amenity> _amenities = {...p.amenities};
  late final Map<int, (String, String)> _hours = {...p.hours};
  late bool _featured = p.featured;
  bool _hoursChanged = false;
  bool _busy = false;
  List<VenuePhoto>? _photos;

  @override
  void dispose() {
    for (final c in [_name, _area, _type, _tags, _lat, _lng, _wifi, _price, _phone, _whatsapp]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _area.text.trim().isEmpty) {
      toast(context, tr('اكتب اسم المكان والمنطقة'));
      return;
    }
    setState(() => _busy = true);
    try {
      await repoOf(context).updateVenue(
        p.id,
        photos: _photos,
        name: _name.text,
        area: _area.text,
        category: _category,
        typeLabel: _type.text,
        priceLevel: _priceLevel,
        tags: _tags.text.split(RegExp('[،,]')).map((t) => t.trim()).where((t) => t.isNotEmpty).toList(),
        moods: _moods.toList(),
        lat: double.tryParse(_lat.text.trim()),
        lng: double.tryParse(_lng.text.trim()),
        hours: _hoursChanged ? _hours : null,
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

  Future<void> _pickTime(int day, bool opening) async {
    final current = _hours[day] ?? ('12:00', '00:00');
    final parts = (opening ? current.$1 : current.$2).split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.tryParse(parts[0]) ?? 12, minute: int.tryParse(parts.last) ?? 0),
    );
    if (picked == null) return;
    final hhmm = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      _hoursChanged = true;
      _hours[day] = opening ? (hhmm, current.$2) : (current.$1, hhmm);
    });
  }

  void _copyToAll(int day) {
    final h = _hours[day];
    setState(() {
      _hoursChanged = true;
      for (final d in _week) {
        if (h == null) {
          _hours.remove(d);
        } else {
          _hours[d] = h;
        }
      }
    });
  }

  Future<void> _setFlag({bool? featured, bool? active}) async {
    try {
      await repoOf(context).adminSetPlaceFlags(p.id, featured: featured, active: active);
      if (!mounted) return;
      if (featured != null) setState(() => _featured = featured);
      await context.read<AppState>().refreshPlaces();
      if (mounted) toast(context, tr('انحفظت المعلومات'));
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  Widget _field(String label, TextEditingController c,
          {String? hint, TextInputType? keyboard, bool ltr = false, double top = 14}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FieldLabel(label, top: top),
        TextField(
          controller: c,
          keyboardType: keyboard,
          textDirection: ltr ? TextDirection.ltr : null,
          decoration: InputDecoration(hintText: hint),
        ),
      ]);

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 26, bottom: 2),
        child: Text(title, style: Txt.title3),
      );

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AppState>().profile?.isAdmin ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Photos
        VenuePhotos(
          photos: _photos ?? p.photos.map(VenuePhoto.existing).toList(),
          busy: _busy,
          onChanged: (items) => setState(() => _photos = items),
        ),

        // ── Basics
        _section(tr('المعلومات الأساسية')),
        _field(tr('اسم المكان'), _name, top: 8),
        _field(tr('المنطقة'), _area, hint: tr('مثلاً: زيونة')),
        FieldLabel(tr('القسم')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in PlaceCategory.values)
            PillChip(label: c.singular, icon: c.icon, active: _category == c, onTap: () => setState(() => _category = c)),
        ]),
        _field(tr('نوع المكان'), _type, hint: tr('مثلاً: مطعم مشويات، كافيه وحلويات')),
        FieldLabel(tr('مستوى الأسعار')),
        Wrap(spacing: 8, children: [
          for (final level in [1, 2, 3])
            PillChip(label: r'$' * level, active: _priceLevel == level, onTap: () => setState(() => _priceLevel = level)),
        ]),
        _field(tr('معدل صرف الشخص بالدينار'), _price, hint: '12500', keyboard: TextInputType.number, ltr: true),

        // ── Hours
        _section(tr('أوقات الدوام')),
        Text(tr('لكل يوم وقته. اطفي اليوم إذا المكان مسدود بيه.'), style: Txt.footnote),
        const SizedBox(height: 8),
        for (final d in _week) _dayRow(d),

        // ── Contact & location
        _section(tr('التواصل والموقع')),
        _field(tr('رقم الهاتف'), _phone, hint: '07700000000', keyboard: TextInputType.phone, ltr: true, top: 8),
        _field(tr('واتساب (بدون +)'), _whatsapp, hint: '9647700000000', keyboard: TextInputType.phone, ltr: true),
        Row(children: [
          Expanded(child: _field(tr('خط العرض'), _lat, hint: '33.3152', keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true), ltr: true)),
          const SizedBox(width: 10),
          Expanded(child: _field(tr('خط الطول'), _lng, hint: '44.3661', keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true), ltr: true)),
        ]),
        const SizedBox(height: 4),
        Text(tr('من خرائط Google: اضغط على المكان مطولاً وانسخ الرقمين.'), style: Txt.footnote),

        // ── Services, moods, tags
        _section(tr('الخدمات والأجواء')),
        FieldLabel(tr('الخدمات'), top: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in Amenity.values)
            PillChip(
              label: a.label,
              icon: a.icon,
              active: _amenities.contains(a),
              onTap: () => setState(() => _amenities.contains(a) ? _amenities.remove(a) : _amenities.add(a)),
            ),
        ]),
        if (_amenities.contains(Amenity.wifi))
          _field(tr('سرعة الواي فاي (ميگا)'), _wifi, keyboard: TextInputType.number, ltr: true),
        FieldLabel(tr('يناسب')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in Mood.values)
            PillChip(
              label: m.label,
              active: _moods.contains(m),
              onTap: () => setState(() => _moods.contains(m) ? _moods.remove(m) : _moods.add(m)),
            ),
        ]),
        _field(tr('كلمات تميّز المكان'), _tags, hint: tr('مثلاً: إطلالة، مشويات، جلسات عائلية')),

        // ── Admin only
        if (admin) ...[
          _section(tr('إدارة Outly')),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('مميز بالصفحة الرئيسية')),
            value: _featured,
            onChanged: _busy ? null : (v) => _setFlag(featured: v),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('إخفاء المكان من التطبيق'), style: TextStyle(color: AppColors.danger)),
            subtitle: Text(tr('يختفي عن الزباين. ترجعه من لوحة الإدارة.')),
            onTap: _busy
                ? null
                : () async {
                    final ok = await confirmDestructive(context,
                        title: trf('تخفي «{0}»؟', [p.name]), action: tr('أخفيه'));
                    if (ok) await _setFlag(active: false);
                  },
          ),
        ],

        const SizedBox(height: 24),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
          onPressed: _busy ? null : _save,
          child: Text(_busy ? tr('جاري الحفظ…') : tr('احفظ')),
        ),
      ],
    );
  }

  Widget _dayRow(int day) {
    final h = _hours[day];
    final open = h != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 74, child: Text(_dayName(day), style: const TextStyle(fontWeight: FontWeight.w600))),
        Switch.adaptive(
          value: open,
          onChanged: (v) => setState(() {
            _hoursChanged = true;
            if (v) {
              _hours[day] = _hours.values.isNotEmpty ? _hours.values.first : ('12:00', '00:00');
            } else {
              _hours.remove(day);
            }
          }),
        ),
        const SizedBox(width: 4),
        if (open) ...[
          _timeButton(formatTime12(h.$1), () => _pickTime(day, true)),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('–')),
          _timeButton(formatTime12(h.$2), () => _pickTime(day, false)),
        ] else
          Expanded(child: Text(tr('مسدود'), style: Txt.secondary)),
        if (open) ...[
          const Spacer(),
          IconButton(
            tooltip: tr('نفس الوقت لكل الأيام'),
            icon: const Icon(Icons.copy_all_outlined, size: 20),
            onPressed: () => _copyToAll(day),
          ),
        ],
      ]),
    );
  }

  Widget _timeButton(String label, VoidCallback onTap) => OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 38), padding: const EdgeInsets.symmetric(horizontal: 10)),
        onPressed: onTap,
        child: Text(label, style: const TextStyle(fontSize: 13)),
      );
}
