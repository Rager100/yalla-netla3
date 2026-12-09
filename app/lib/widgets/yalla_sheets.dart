import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

/// Opens the review form. Returns the points earned, or null if cancelled.
Future<int?> showReviewSheet(BuildContext context, {String? placeId}) async {
  if (!await requireSignIn(context) || !context.mounted) return null;
  return showAppSheet<int>(context, title: 'اكتب تقييم', builder: (_) => _ReviewForm(initialPlace: placeId));
}

class _ReviewForm extends StatefulWidget {
  const _ReviewForm({this.initialPlace});
  final String? initialPlace;

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  late String? _placeId = widget.initialPlace;
  int _rating = 0;
  final _body = TextEditingController();
  XFile? _photo;
  XFile? _video;
  bool _busy = false;

  bool get _valid => _placeId != null && _rating > 0 && _body.text.trim().length >= 10;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool video}) async {
    final picker = ImagePicker();
    final file = video
        ? await picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(seconds: 60))
        : await picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 2000);
    if (file == null) return;
    setState(() {
      if (video) {
        _video = file;
      } else {
        _photo = file;
      }
    });
  }

  Future<MediaUpload?> _toUpload(XFile? f, {required bool video}) async {
    if (f == null) return null;
    final ext = f.name.contains('.') ? f.name.split('.').last.toLowerCase() : (video ? 'mp4' : 'jpg');
    final type = f.mimeType ??
        switch (ext) {
          'png' => 'image/png',
          'webp' => 'image/webp',
          'heic' => 'image/heic',
          'mov' => 'video/quicktime',
          'mp4' => 'video/mp4',
          _ => video ? 'video/mp4' : 'image/jpeg',
        };
    return MediaUpload(bytes: await f.readAsBytes(), fileName: video ? 'video.$ext' : 'photo.$ext', contentType: type);
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    final repo = repoOf(context);
    final app = context.read<AppState>();
    try {
      final earned = await repo.addReview(
        placeId: _placeId!,
        rating: _rating,
        body: _body.text,
        photo: await _toUpload(_photo, video: false),
        video: await _toUpload(_video, video: true),
      );
      await Future.wait([app.refreshProfile(), app.refreshPlaces()]);
      if (mounted) Navigator.of(context).pop(earned);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toastError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final places = context.watch<AppState>().places;
    final preview = Points.forReview(photo: _photo != null, video: _video != null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('المكان', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: _placeId,
          hint: const Text('اختار المكان'),
          isExpanded: true,
          dropdownColor: AppColors.surface2,
          items: [
            for (final p in places) DropdownMenuItem(value: p.id, child: Text('${p.name} — ${p.area}')),
          ],
          onChanged: (v) => setState(() => _placeId = v),
        ),
        const SizedBox(height: 16),
        const Text('تقييمك', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        DotRatingPicker(value: _rating, onChanged: (v) => setState(() => _rating = v)),
        const SizedBox(height: 16),
        const Text('شنو عجبك أو ما عجبك؟', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: _body,
          minLines: 4,
          maxLines: 8,
          maxLength: 2000,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: 'الأكل، الخدمة، الجلسة، الأسعار... (10 أحرف على الأقل)'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _UploadButton(
                icon: Icons.image_outlined,
                label: _photo != null ? 'صورة ✓' : 'صورة +${Points.photo}',
                active: _photo != null,
                onTap: () {
                  if (_photo != null) {
                    setState(() => _photo = null);
                  } else {
                    _pick(video: false);
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _UploadButton(
                icon: Icons.videocam_outlined,
                label: _video != null ? 'فيديو ✓' : 'فيديو +${Points.video}',
                active: _video != null,
                onTap: () {
                  if (_video != null) {
                    setState(() => _video = null);
                  } else {
                    _pick(video: true);
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _valid && !_busy ? _submit : null,
          child: _busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black))
              : Text('انشر التقييم · +$preview نقطة'),
        ),
      ],
    );
  }
}

class _UploadButton extends StatelessWidget {
  const _UploadButton({required this.icon, required this.label, required this.active, required this.onTap});

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.accentDeep,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: active ? AppColors.accent : AppColors.accentLine),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: active ? AppColors.accent : Colors.white),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: active ? AppColors.accent : Colors.white)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Table booking form. Returns true when a booking was created.
Future<bool?> showBookingSheet(BuildContext context, Place place) async {
  if (!await requireSignIn(context) || !context.mounted) return null;
  return showAppSheet<bool>(context, title: 'حجز طاولة — ${place.name}', builder: (_) => _BookingForm(place: place));
}

class _BookingForm extends StatefulWidget {
  const _BookingForm({required this.place});
  final Place place;

  @override
  State<_BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<_BookingForm> {
  DateTime _date = dateOnly(DateTime.now());
  TimeOfDay _time = const TimeOfDay(hour: 20, minute: 0);
  int _people = 2;
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String get _timeText => '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await repoOf(context).createBooking(
            placeId: widget.place.id,
            date: _date,
            time: _timeText,
            people: _people,
            note: _note.text,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PickerTile(
          icon: Icons.calendar_today_outlined,
          label: 'اليوم',
          value: formatDate(_date),
          onTap: () async {
            final now = DateTime.now();
            final d = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: dateOnly(now),
              lastDate: now.add(const Duration(days: 90)),
            );
            if (d != null) setState(() => _date = d);
          },
        ),
        const SizedBox(height: 10),
        _PickerTile(
          icon: Icons.schedule,
          label: 'الساعة',
          value: _timeText,
          onTap: () async {
            final t = await showTimePicker(context: context, initialTime: _time);
            if (t != null) setState(() => _time = t);
          },
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            const Expanded(child: Text('عدد الأشخاص', style: TextStyle(fontWeight: FontWeight.w600))),
            IconButton.outlined(
              tooltip: 'أقل',
              onPressed: _people > 1 ? () => setState(() => _people--) : null,
              icon: const Icon(Icons.remove),
            ),
            SizedBox(width: 40, child: Text('$_people', textAlign: TextAlign.center, style: Txt.h3)),
            IconButton.outlined(
              tooltip: 'أكثر',
              onPressed: _people < 20 ? () => setState(() => _people++) : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _note,
          maxLength: 300,
          decoration: const InputDecoration(hintText: 'ملاحظة (اختياري): جلسة خارجية، عيد ميلاد...'),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black))
              : const Text('أكّد الحجز'),
        ),
        const SizedBox(height: 8),
        const Text('المطعم يأكد الحجز ويوصلك إشعار.', style: Txt.small, textAlign: TextAlign.center),
      ],
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({required this.icon, required this.label, required this.value, required this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.border)),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: AppColors.accent),
        title: Text(label, style: Txt.small),
        subtitle: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white)),
        trailing: const Icon(Icons.chevron_left),
      ),
    );
  }
}
