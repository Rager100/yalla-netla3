import '../../services/supabase_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../l10n/tr.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/yalla_theme.dart';
import '../../widgets/yalla_map.dart';
import '../../widgets/yalla_widgets.dart';

class DirectoryActions extends StatelessWidget {
  const DirectoryActions({super.key, required this.selected, required this.onAdded, this.onLinked});
  final VoidCallback? onLinked;
  final String? selected;
  final ValueChanged<String> onAdded;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.profile?.isAdmin != true) return const SizedBox.shrink();
    final add = isEn ? 'Add venue' : 'إضافة مكان';
    final invite = isEn ? 'Create owner account' : 'إنشاء حساب صاحب مشروع';
    return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          FilledButton.icon(
              icon: const Icon(Icons.add_location_alt_outlined),
              label: Text(add),
              onPressed: () async {
                final id =
                    await showAppSheet<String>(context, title: add, builder: (_) => const NewVenueForm());
                if (id == null || !context.mounted) return;
                await app.refreshPlaces();
                if (!context.mounted) return;
                if (app.placeById(id) == null) {
                  toast(context,
                      isEn ? 'Saved. Refresh to load the venue.' : 'انحفظ المكان، حدّث القائمة حتى يظهر.');
                  return;
                }
                onAdded(id);
                toast(
                    context,
                    isEn
                        ? 'Published. Edit the venue to add photos and hours.'
                        : 'اننشر المكان. من التعديل ضيف الصور والدوام.');
              }),
          const SizedBox(height: 8),
          OutlinedButton.icon(
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: Text(invite),
              onPressed: app.places.isEmpty
                  ? null
                  : () async {
                      final result = await showAppSheet<String>(context,
                          title: invite,
                          builder: (_) => NewOwnerForm(places: app.places, selected: selected));
                      if (context.mounted && result != null) {
                        onLinked?.call();
                        await showDialog<void>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                                    title: Text(isEn ? 'Account linked' : 'انربط الحساب بالمكان'),
                                    content: Text(result == 'created'
                                        ? (isEn
                                            ? 'Ask the owner to check their email and choose a password.'
                                            : 'خلّي صاحب المشروع يفتح بريده ويحدد كلمة المرور من الرابط.')
                                        : (isEn
                                            ? 'Email could not be sent. The owner can use Forgot password in Outly.'
                                            : 'تعذّر إرسال الرابط. صاحب المشروع يگدر يستخدم «نسيت كلمة المرور» من التطبيق.')),
                                    actions: [
                                      TextButton(
                                          onPressed: () => Navigator.pop(ctx),
                                          child: Text(isEn ? 'Done' : 'تم'))
                                    ]));
                      }
                    })
        ]));
  }
}

String? _required(String? s) => s == null || s.trim().isEmpty ? (isEn ? 'Required' : 'مطلوب') : null;

class NewVenueForm extends StatefulWidget {
  const NewVenueForm({super.key});
  @override
  State<NewVenueForm> createState() => _NewVenueFormState();
}

class _NewVenueFormState extends State<NewVenueForm> {
  final form = GlobalKey<FormState>();
  String name = '', area = '', phone = '';
  PlaceCategory category = PlaceCategory.restaurant;
  int price = 0;
  LatLng? location;
  String? error;
  bool busy = false;
  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    final point = location;
    if (point == null) {
      setState(() => error = isEn ? 'Tap the map to set a pin' : 'حدد موقع المكان على الخريطة');
      return;
    }
    form.currentState!.save();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final id = await repoOf(context).adminAddPlace(
          name: name,
          area: area,
          category: category,
          phone: phone,
          price: price,
          lat: point.latitude,
          lng: point.longitude);
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e is StateError
              ? (isEn ? 'This venue already exists here' : 'المكان مسجل بنفس الموقع')
              : friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Form(
      key: form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextFormField(
            decoration: InputDecoration(labelText: isEn ? 'Venue name' : 'اسم المكان'),
            maxLength: 100,
            validator: _required,
            onSaved: (v) => name = v!.trim()),
        TextFormField(
            decoration: InputDecoration(labelText: isEn ? 'Area' : 'المنطقة'),
            maxLength: 80,
            validator: _required,
            onSaved: (v) => area = v!.trim()),
        DropdownButtonFormField<PlaceCategory>(
            initialValue: category,
            isExpanded: true,
            decoration: InputDecoration(labelText: isEn ? 'Category' : 'التصنيف'),
            items: [
              for (final c in PlaceCategory.values) DropdownMenuItem(value: c, child: Text(c.singular))
            ],
            onChanged: (v) => category = v!),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
            initialValue: price,
            decoration: InputDecoration(labelText: isEn ? 'Price level' : 'مستوى الأسعار'),
            items: [
              for (int i = 0; i <= 3; i++)
                DropdownMenuItem(
                    value: i,
                    child: Text(
                        (isEn
                        ? ['Not set', 'Budget', 'Moderate', 'Premium']
                        : ['غير محدد', 'اقتصادي', 'متوسط', 'مرتفع'])[i]))
            ],
            onChanged: (v) => price = v!),
        const SizedBox(height: 12),
        TextFormField(
            decoration: InputDecoration(labelText: isEn ? 'Phone (optional)' : 'الهاتف (اختياري)'),
            keyboardType: TextInputType.phone,
            validator: (v) => v!.trim().isEmpty ||
                    RegExp(r'^[+]?[0-9 ()-]{7,22}$').hasMatch(v.trim()) &&
                        v.replaceAll(RegExp(r'\D'), '').length >= 7
                ? null
                : (isEn ? 'Check phone number' : 'تحقق من رقم الهاتف'),
            onSaved: (v) => phone = v!.trim()),
        const SizedBox(height: 16),
        Text(isEn ? 'Tap the exact location on the map' : 'اضغط على موقع المكان بالخريطة',
            style: Txt.headline),
        const SizedBox(height: 8),
        SizedBox(
            height: 235,
            child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: FlutterMap(
                    options: MapOptions(
                        initialCenter: baghdad,
                        initialZoom: 11,
                        maxZoom: 18,
                        onTap: (_, p) {
                          FocusScope.of(context).unfocus();
                          setState(() {
                            location = p;
                            error = null;
                          });
                        }),
                    children: [
                      const BaseMap(warm: true),
                      if (location != null)
                        MarkerLayer(markers: [
                          Marker(
                              point: location!,
                              alignment: Alignment.topCenter,
                              width: 42,
                              height: 42,
                              child: Icon(Icons.location_pin, color: AppColors.accentInk, size: 42))
                        ]),
                      const MapCredit()
                    ]))),
        if (location != null)
          Text('${location!.latitude.toStringAsFixed(6)}, ${location!.longitude.toStringAsFixed(6)}',
              textDirection: TextDirection.ltr, textAlign: TextAlign.center),
        if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        const SizedBox(height: 14),
        FilledButton(
            onPressed: busy ? null : save,
            child: Text(busy
                ? '…'
                : isEn
                    ? 'Publish venue'
                    : 'نشر المكان'))
      ]));
}

class NewOwnerForm extends StatefulWidget {
  const NewOwnerForm({super.key, required this.places, required this.selected});
  final List<Place> places;
  final String? selected;
  @override
  State<NewOwnerForm> createState() => _NewOwnerFormState();
}

class _NewOwnerFormState extends State<NewOwnerForm> {
  final form = GlobalKey<FormState>();
  late String? id = widget.selected;
  String name = '', email = '';
  String? error;
  bool busy = false;
  Future<void> create() async {
    if (busy || !form.currentState!.validate()) return;
    form.currentState!.save();
    final place = widget.places.firstWhere((p) => p.id == id);
    setState(() {
      busy = true;
      error = null;
    });
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: Text(isEn ? 'Grant owner access?' : 'تمنح صلاحية مالك؟'),
                content: Text(
                    '${place.name} • ${place.area}\n$email\n\n${isEn ? 'The new account can edit this venue and manage bookings. A password setup email will be requested.' : 'الحساب الجديد يگدر يعدّل هذا المكان ويدير حجوزاته. راح نرسل رابط تعيين كلمة المرور على الإيميل.'}'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false), child: Text(isEn ? 'Cancel' : 'إلغاء')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(isEn ? 'Create and send' : 'إنشاء وإرسال'))
                ]));
    if (!mounted) return;
    if (confirm != true) {
      setState(() => busy = false);
      return;
    }
    try {
      final code = await repoOf(context).adminCreateOwner(name: name, email: email, placeId: place.id);
      if (!mounted) return;
      if (code == 'created' || code == 'mail_failed') {
        Navigator.pop(context, code);
        return;
      }
      setState(() => error = switch (code) {
            'exists' => isEn
                ? 'Already registered. Link this email under Owners and staff.'
                : 'الإيميل مسجّل. اربطه من «المالكين والموظفين».',
            'unlinked' => isEn
                ? 'Account created. Link it manually under Owners and staff.'
                : 'انعمل الحساب بس ما انربط. اربطه من «المالكين والموظفين».',
            'forbidden' => isEn ? 'App administrator only' : 'لمالك التطبيق فقط',
            _ => isEn
                ? 'Could not confirm. Check Owners and staff before retrying.'
                : 'ما تأكدنا من النتيجة. راجع المالكين والموظفين قبل الإعادة.',
          });
    } catch (e) {
      if (mounted) setState(() => error = friendlyError(e));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Form(
      key: form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DropdownButtonFormField<String>(
            initialValue: id,
            isExpanded: true,
            validator: _required,
            decoration: InputDecoration(labelText: isEn ? 'Venue' : 'المكان'),
            items: [
              for (final p in widget.places)
                DropdownMenuItem(
                    value: p.id, child: Text('${p.name} · ${p.area}', overflow: TextOverflow.ellipsis))
            ],
            onChanged: busy ? null : (v) => id = v),
        const SizedBox(height: 14),
        TextFormField(
            enabled: !busy,
            decoration: InputDecoration(labelText: isEn ? 'Owner name' : 'اسم صاحب المشروع'),
            maxLength: 80,
            validator: _required,
            onSaved: (v) => name = v!.trim()),
        TextFormField(
            enabled: !busy,
            keyboardType: TextInputType.emailAddress,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            decoration: InputDecoration(labelText: isEn ? 'Owner email' : 'إيميل صاحب المشروع'),
            validator: (v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v!.trim())
                ? null
                : (isEn ? 'Check email' : 'تحقق من الإيميل'),
            onSaved: (v) => email = v!.trim().toLowerCase()),
        const SizedBox(height: 12),
        Text(
            isEn
                ? 'Already registered? Use Owners and staff to link an existing account.'
                : 'إذا عنده حساب، اربطه من «المالكين والموظفين».',
            style: Txt.secondary),
        if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        const SizedBox(height: 14),
        FilledButton(
            onPressed: busy ? null : create,
            child: Text(busy
                ? '…'
                : isEn
                    ? 'Review access'
                    : 'مراجعة الصلاحية'))
      ]));
}
