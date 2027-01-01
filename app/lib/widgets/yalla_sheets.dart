import 'dart:ui' show ImageFilter;
import 'package:yalla_netla3/widgets/glass_surface.dart';
import 'package:yalla_netla3/widgets/app_motion.dart';
import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/widgets/outly.dart';
import 'package:yalla_netla3/l10n/tr.dart';

// ─────────────────────────────────────────────────────────────── shared form parts

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.top = 18});
  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top, bottom: 8),
        child: Text(text, style: Txt.headline),
      );
}

/// Horizontal strip of the next [days] days: "اليوم", "باچر", then weekday names.
class DayStrip extends StatelessWidget {
  const DayStrip({super.key, required this.selected, required this.onChanged, this.days = 14, this.start});

  final DateTime? start;

  final DateTime selected;
  final ValueChanged<DateTime> onChanged;
  final int days;

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(start ?? DateTime.now());
    final sel = dateOnly(selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: days,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final day = DateTime(today.year, today.month, today.day + i);
              final active = day == sel;
              final top = i == 0 ? tr('اليوم') : (i == 1 ? tr('باچر') : weekdayName(day));
              final fg = active ? AppColors.onAccent : AppColors.label;
              return Tappable(
                label: formatDate(day),
                selected: active,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(day);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 66,
                  decoration: glassBox(radius: 16, color: active ? AppColors.accent : null, lifted: false),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(top, style: TextStyle(fontSize: 12, color: active ? AppColors.onAccent : AppColors.secondary)),
                      const SizedBox(height: 2),
                      Text('${day.day}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: fg)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Text(formatDate(sel), style: Txt.footnote),
      ],
    );
  }
}

/// − value + control.
class CountStepper extends StatelessWidget {
  const CountStepper({super.key, required this.value, required this.onChanged, this.min = 1, this.max = 20});

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    Widget button(IconData icon, String label, bool enabled, int next) => Tappable(
          label: label,
          onTap: enabled
              ? () {
                  HapticFeedback.selectionClick();
                  onChanged(next);
                }
              : null,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: enabled ? AppColors.label : AppColors.border, width: 1.2),
                ),
                child: Icon(icon, size: 16, color: enabled ? AppColors.label : AppColors.border),
              ),
            ),
          ),
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(AppIcons.minus, tr('أقل'), value > min, value - 1),
        SizedBox(
          width: 44,
          child: Semantics(
            liveRegion: true,
            child: Text('$value', textAlign: TextAlign.center, style: Txt.title3),
          ),
        ),
        button(AppIcons.plus, tr('أكثر'), value < max, value + 1),
      ],
    );
  }
}

Widget _busyOr(bool busy, String label) => busy
    ? SizedBox(width: 22, height: 22, child: CupertinoActivityIndicator(color: AppColors.onLabel))
    : Text(label);

// ─────────────────────────────────────────────────────────────── review

/// Opens the review form. Returns the points earned, or null if cancelled.
Future<int?> showReviewSheet(BuildContext context, {String? placeId}) async {
  if (!await requireSignIn(context) || !context.mounted) return null;
  return showAppSheet<int>(context, title: tr('اكتب تقييم'), builder: (_) => _ReviewForm(initialPlace: placeId));
}

List<String> get _ratingWords => ['', tr('ما عجبني'), tr('مقبول'), tr('زين'), tr('كلش زين'), tr('ممتاز')];

class _ReviewForm extends StatefulWidget {
  const _ReviewForm({this.initialPlace});
  final String? initialPlace;

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  late String? _placeId = widget.initialPlace;
  int _rating = 0;
  final Map<Aspect, int> _aspects = {};
  final Set<String> _liked = {};
  final Set<String> _disliked = {};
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
    try {
      final picker = ImagePicker();
      final file = video
          ? await picker.pickVideo(source: ImageSource.gallery, maxDuration: const Duration(seconds: 60))
          : await picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 2000);
      if (file == null || !mounted) return;
      setState(() {
        if (video) {
          _video = file;
        } else {
          _photo = file;
        }
      });
    } catch (_) {
      if (mounted) toast(context, tr('اسمح للتطبيق يوصل للصور من الإعدادات'));
    }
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
        aspects: _aspects,
        liked: [for (final t in likedTags) if (_liked.contains(t)) t],
        disliked: [for (final t in dislikedTags) if (_disliked.contains(t)) t],
      );
      HapticFeedback.mediumImpact();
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
    final all = context.watch<AppState>().places;
    // The place we came from goes first.
    final places = [
      ...all.where((p) => p.id == widget.initialPlace),
      ...all.where((p) => p.id != widget.initialPlace),
    ];
    final preview = Points.forReview(photo: _photo != null, video: _video != null);
    final remaining = 10 - _body.text.trim().length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(tr('وين رحت؟'), top: 0),
        SizedBox(
          height: 108,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: places.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final p = places[i];
              final on = p.id == _placeId;
              final photos = p.photos;
              return Tappable(
                label: p.name,
                selected: on,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _placeId = p.id);
                },
                child: SizedBox(
                  width: 76,
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: on ? AppColors.label : Colors.transparent, width: 2.5),
                        ),
                        child: Stack(
                          children: [
                            PlaceImage(
                              url: photos.isEmpty ? null : photos.first,
                              fallback: p.color,
                              width: 62,
                              height: 62,
                              radius: 31,
                            ),
                            if (on)
                              PositionedDirectional(
                                bottom: 0,
                                end: 0,
                                child: CircleAvatar(
                                  radius: 10,
                                  backgroundColor: AppColors.label,
                                  child: Icon(AppIcons.checkmark_alt, size: 13, color: AppColors.onLabel),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        p.name,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, height: 1.2, fontWeight: on ? FontWeight.w700 : FontWeight.w400),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        FieldLabel(tr('شلون كانت تجربتك؟')),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var n = 1; n <= 5; n++)
              Tappable(
                label: trf('{0} من 5', [n]),
                selected: _rating == n,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _rating = n);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    n <= _rating ? AppIcons.star_fill : AppIcons.star,
                    size: 40,
                    color: n <= _rating ? AppColors.star : AppColors.border,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          _rating == 0 ? tr('دوس على النجوم') : _ratingWords[_rating],
          textAlign: TextAlign.center,
          style: _rating == 0 ? Txt.footnote : Txt.headline,
        ),
        if (_rating > 0) ...[
          FieldLabel(tr('بالتفصيل (اختياري)')),
          for (final a in Aspect.values)
            if (a != Aspect.food || _categoryOf(all, _placeId) != PlaceCategory.entertainment)
              _AspectStars(aspect: a, value: _aspects[a] ?? 0, onChanged: (v) => setState(() => _aspects[a] = v)),
          FieldLabel(tr('شنو عجبك؟')),
          TagChoice(options: likedTags, selected: _liked, onToggle: (t) => setState(() => _liked.toggleTag(t))),
          FieldLabel(tr('شنو ما عجبك؟')),
          TagChoice(options: dislikedTags, selected: _disliked, onToggle: (t) => setState(() => _disliked.toggleTag(t))),
        ],
        FieldLabel(tr('احچيلنا أكثر')),
        TextField(
          controller: _body,
          minLines: 4,
          maxLines: 8,
          maxLength: 2000,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: tr('الأكل، الخدمة، الجلسة، الأسعار…'),
            helperText: remaining > 0 ? trf('باقي {0} أحرف على الأقل', [remaining]) : null,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _MediaTile(
                icon: AppIcons.photo,
                label: tr('أضف صورة'),
                pickedLabel: tr('انضافت الصورة'),
                points: Points.photo,
                picked: _photo != null,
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
              child: _MediaTile(
                icon: AppIcons.videocam,
                label: tr('أضف فيديو'),
                pickedLabel: tr('انضاف الفيديو'),
                points: Points.video,
                picked: _video != null,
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
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _valid && !_busy ? _submit : null,
          child: _busyOr(_busy, trf('انشر التقييم · {0} نقطة', [(plusPoints(preview))])),
        ),
        const SizedBox(height: 10),
        Text(isEn?'Your name, review and media will be public. Only share content you have the right to post. Abuse and spam may result in removal and posting restrictions.':'اسمك وتقييمك والصور والفيديو راح تظهر للكل. انشر بس محتوى عندك حق تنشره. الإساءة والإزعاج ممكن يسببون حذف المحتوى ومنع النشر.', style: Txt.footnote, textAlign: TextAlign.center),
      ],
    );
  }
}

extension on Set<String> {
  void toggleTag(String t) => contains(t) ? remove(t) : add(t);
}

PlaceCategory? _categoryOf(List<Place> all, String? id) {
  for (final p in all) {
    if (p.id == id) return p.category;
  }
  return null;
}

class _AspectStars extends StatelessWidget {
  const _AspectStars({required this.aspect, required this.value, required this.onChanged});
  final Aspect aspect;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 72, child: Text(aspect.label, style: Txt.subhead)),
        for (var n = 1; n <= 5; n++)
          Tappable(
            label: trf('{0} {1} من 5', [(aspect.label), n]),
            selected: value == n,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(n);
            },
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(
                n <= value ? AppIcons.star_fill : AppIcons.star,
                size: 24,
                color: n <= value ? AppColors.star : AppColors.border,
              ),
            ),
          ),
      ],
    );
  }
}

/// Multi-select tag chips.
class TagChoice extends StatelessWidget {
  const TagChoice({super.key, required this.options, required this.selected, required this.onToggle});
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in options)
          PillChip(label: tr(t), active: selected.contains(t), onTap: () => onToggle(t)),
      ],
    );
  }
}

class _MediaTile extends StatelessWidget {
  const _MediaTile({
    required this.icon,
    required this.label,
    required this.pickedLabel,
    required this.points,
    required this.picked,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String pickedLabel;
  final int points;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      label: picked ? trf('{0}، دوس حتى تشيلها', [pickedLabel]) : trf('{0}، {1} نقطة', [label, (plusPoints(points))]),
      selected: picked,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 84,
        decoration: glassBox(radius: 18, color: picked ? AppColors.accentTint : null, lifted: false)
            .copyWith(border: Border.all(color: picked ? AppColors.accentInk : AppColors.glassLine, width: 1.2)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(picked ? AppIcons.checkmark_circle_fill : icon, size: 24, color: picked ? AppColors.accentInk : AppColors.label),
            const SizedBox(height: 4),
            Text(picked ? pickedLabel : label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            Text(
              picked ? tr('دوس حتى تشيلها') : trf('{0} نقطة', [(plusPoints(points))]),
              style: TextStyle(fontSize: 12, color: picked ? AppColors.secondary : AppColors.accentInk, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────── booking

/// People book a court at a padel club and a table anywhere else.
String bookingTitle(Place place) =>
    place.typeLabel.contains('بادل') ? (isEn ? 'Book a court' : 'احجز ملعب') : tr('احجز طاولة');

/// Table booking form. Returns true when a booking was created.
Future<bool?> showBookingSheet(BuildContext context, Place place, {DateTime? day, String? note}) async {
  if (!place.acceptsBookings) return null;
  if (!await requireSignIn(context) || !context.mounted) return null;
  final points = context.read<AppState>().profile?.points ?? 0;
  if (points < Points.bookingMin) {
    await showAppSheet<void>(context, title: tr('الحجز لأعضاء «مستكشف»'), builder: (_) => _BookingLocked(points: points));
    return null;
  }
  return showAppSheet<bool>(
    context,
    title: bookingTitle(place),
    builder: (_) => _BookingForm(place: place, day: day, note: note),
  );
}

class _BookingLocked extends StatelessWidget {
  const _BookingLocked({required this.points});
  final int points;

  @override
  Widget build(BuildContext context) {
    final left = Points.bookingMin - points;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(AppIcons.lock_fill, size: 40, color: AppColors.rose),
        const SizedBox(height: 10),
        Text(trf('حجز الطاولات يفتح من مستوى «مستكشف» ({0} نقطة)، حتى الأماكن تستلم حجوزات من ناس جربوا التطبيق فعلاً.', [(Points.bookingMin)]),
            style: Txt.body, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: (points / Points.bookingMin).clamp(0, 1).toDouble(),
            minHeight: 10,
            color: AppColors.accentInk,
            backgroundColor: AppColors.accentTint,
          ),
        ),
        const SizedBox(height: 8),
        Text(trf('عندك {0} نقطة · باقيلك {1}', [points, left]), style: Txt.secondary, textAlign: TextAlign.center),
        const SizedBox(height: 14),
        Text(trf('قيّم مكان (+{0})، ضيف صورة (+{1}) أو فيديو (+{2})، واستخدم عرض بالمكان (+{3}).', [(Points.review), (Points.photo), (Points.video), (Points.visit)]),
            style: Txt.footnote, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            final router = GoRouter.of(context);
            Navigator.pop(context);
            router.push('/review');
          },
          child: Text(tr('اكتب تقييم واجمع نقاط')),
        ),
      ],
    );
  }
}

const _slots = ['12:00', '13:00', '14:00', '15:00', '17:00', '18:00', '19:00', '20:00', '20:30', '21:00', '21:30', '22:00'];

class _BookingForm extends StatefulWidget {
  const _BookingForm({required this.place, this.day, this.note});
  final Place place;
  final DateTime? day;
  final String? note;

  @override
  State<_BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<_BookingForm> {
  late DateTime _date;
  String? _time;
  int _people = 2;
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final today = dateOnly(baghdadNow());
    final asked = widget.day == null ? null : dateOnly(widget.day!);
    _date = asked != null && !asked.isBefore(today) ? asked : today;
    if (asked == null) {
      for (var i = 0; i < 14; i++) {
        final candidate = DateTime(today.year, today.month, today.day + i);
        if (_defaultSlot(candidate) != null) {
          _date = candidate;
          break;
        }
      }
    }
    _time = _defaultSlot(_date);
    final n = widget.note;
    if (n != null) _note.text = n;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool _unavailable(DateTime day, String slot) =>
      !canRequestSlot(widget.place.hours, day, slot, baghdadNow());

  String? _defaultSlot(DateTime day) {
    final open = _slots.where((s) => !_unavailable(day, s)).toList();
    if (open.isEmpty) return null;
    return open.contains('20:00') ? '20:00' : open.first;
  }

  Future<void> _submit() async {
    final time = _time;
    if (time == null || _busy) return;
    if (_unavailable(_date, time)) {
      setState(() => _time = _defaultSlot(_date));
      toast(context, isEn ? 'Please choose a new time.' : 'اختار موعد جديد.');
      return;
    }
    setState(() => _busy = true);
    try {
      final app = context.read<AppState>();
      await repoOf(context).createBooking(
            placeId: widget.place.id,
            date: _date,
            time: time,
            people: _people,
            note: _note.text,
          );
      app.bookingsChanged();
      HapticFeedback.mediumImpact();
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
    final p = widget.place;
    final photos = p.photos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PlaceImage(url: photos.isEmpty ? null : photos.first, fallback: p.color, width: 56, height: 56, radius: 12),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: Txt.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('${p.typeLabel} · ${p.area}', style: Txt.footnote),
                ],
              ),
            ),
          ],
        ),
        FieldLabel(tr('اليوم')),
        DayStrip(
          start: baghdadNow(),
          selected: _date,
          onChanged: (d) => setState(() {
            _date = d;
            final t = _time;
            if (t == null || _unavailable(d, t)) _time = _defaultSlot(d);
          }),
        ),
        FieldLabel(isEn ? 'Time in Baghdad' : 'الساعة بتوقيت بغداد'),
        if (_time == null)
          Text(isEn ? 'No available times. Choose another day.' : 'ماكو مواعيد متاحة. اختار يوم ثاني.', style: Txt.secondary),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _slots)
              Builder(builder: (context) {
                final past = _unavailable(_date, s);
                final active = s == _time;
                return Opacity(
                  opacity: past ? 0.35 : 1,
                  child: Tappable(
                    label: formatTime12(s),
                    selected: active,
                    onTap: past
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            setState(() => _time = s);
                          },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 86,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: glassBox(radius: 14, color: active ? AppColors.accent : null, lifted: false),
                      child: Text(
                        formatTime12(s),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: active ? AppColors.onAccent : AppColors.label,
                          decoration: past ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: Text(tr('كم شخص؟'), style: Txt.headline)),
            CountStepper(value: _people, onChanged: (v) => setState(() => _people = v)),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _note,
          maxLength: 300,
          decoration: InputDecoration(hintText: tr('ملاحظة (اختياري): جلسة خارجية، عيد ميلاد…')),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: _busy || _time == null ? null : _submit,
          child: _busyOr(
            _busy,
            _time == null ? tr('اختار ساعة') : (isEn ? 'Request booking · ${formatTime12(_time!)}' : 'أرسل طلب الحجز · ${formatTime12(_time!)}'),
          ),
        ),
        const SizedBox(height: 10),
        Text(isEn ? 'This is a request. Check My bookings for confirmation.' : 'هذا طلب حجز. تابع التأكيد من حسابي ← حجوزاتي.', style: Txt.footnote, textAlign: TextAlign.center),
      ],
    );
  }
}


// ─────────────────────────────────────────────────────────────── offers

/// Offer details; signed-in guests take a one-time code for the cashier.
Future<void> showOfferSheet(BuildContext context, Offer offer) =>
    showAppSheet<void>(context, title: tr('عرض'), builder: (_) => _OfferView(offer: offer));

class _OfferView extends StatefulWidget {
  const _OfferView({required this.offer});
  final Offer offer;

  @override
  State<_OfferView> createState() => _OfferViewState();
}

class _OfferViewState extends State<_OfferView> {
  Redemption? _code;
  bool _busy = false;
  bool _redeemed = false;
  Timer? _tick;
  int _ticks = 0;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _claim() async {
    if (!await requireSignIn(context) || !mounted) return;
    setState(() => _busy = true);
    try {
      final r = await repoOf(context).claimOffer(widget.offer.id);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _code = r;
        _busy = false;
      });
      _tick?.cancel();
      _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toastError(context, e);
      }
    }
  }

  /// Counts down every second and asks every 4 whether the cashier scanned it.
  Future<void> _onTick() async {
    final c = _code;
    if (!mounted || c == null) return;
    _ticks++;
    if (DateTime.now().isAfter(c.expiresAt)) {
      _tick?.cancel();
      setState(() {});
      return;
    }
    if (_ticks % 4 == 0) {
      try {
        final r = await repoOf(context).redemption(c.id);
        if (!mounted) return;
        if (r?.redeemedAt != null) {
          _tick?.cancel();
          HapticFeedback.heavyImpact();
          setState(() => _redeemed = true);
          context.read<AppState>().refreshProfile();
          return;
        }
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final o = widget.offer;
    final place = app.placeById(o.placeId);
    final photos = place?.photos ?? const <String>[];
    final c = _code;
    final points = app.profile?.points ?? 0;
    final locked = o.minPoints > points;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 130,
            child: Stack(
              fit: StackFit.expand,
              children: [
                PlaceImage(url: photos.isEmpty ? null : photos.first, fallback: place?.color ?? AppColors.accent),
                PositionedDirectional(
                  start: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(8)),
                    child: Text(o.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.onAccent)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(place?.name ?? '', style: Txt.name),
        if (o.details != null) Text(o.details!, style: Txt.secondary),
        Text(
          o.minPoints > 0 ? trf('لأعضاء «{0}» وفوق ({1} نقطة)', [(levelFor(o.minPoints).title), (formatCount(o.minPoints))]) : tr('لكل الأعضاء · مرة باليوم'),
          style: Txt.footnote,
        ),
        const SizedBox(height: 16),
        if (_redeemed)
          const _Done()
        else if (c == null) ...[
          FilledButton(
            onPressed: _busy || (app.signedIn && locked) ? null : _claim,
            child: _busyOr(
              _busy,
              app.signedIn && locked ? trf('تحتاج {0} نقطة بعد', [(formatCount(o.minPoints - points))]) : tr('خذ الكود'),
            ),
          ),
          const SizedBox(height: 8),
          Text(tr('تورّي الكود للكاشير، وتاخذ العرض و+20 نقطة.'), style: Txt.footnote, textAlign: TextAlign.center),
        ] else
          _CodeView(code: c, onRenew: _claim),
      ],
    );
  }
}

class _CodeView extends StatelessWidget {
  const _CodeView({required this.code, required this.onRenew});
  final Redemption code;
  final VoidCallback onRenew;

  @override
  Widget build(BuildContext context) {
    final left = code.expiresAt.difference(DateTime.now());
    final expired = left.isNegative;
    final mm = left.inMinutes.toString();
    final ss = (left.inSeconds % 60).toString().padLeft(2, '0');
    return Column(
      children: [
        Text(tr('ورّي هذا الكود للكاشير'), style: Txt.headline),
        const SizedBox(height: 10),
        Opacity(
          opacity: expired ? 0.2 : 1,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.separator),
            ),
            child: Semantics(
              label: trf('رمز QR للكود {0}', [(code.code)]),
              child: QrImageView(
                data: 'yallanetla3://app/redeem/${code.code}',
                size: 190,
                backgroundColor: Colors.white,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          code.code,
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: 4),
        ),
        const SizedBox(height: 4),
        if (expired) ...[
          Text(tr('خلص وقت الكود'), style: TextStyle(fontSize: 15, color: AppColors.danger, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: onRenew, child: Text(tr('كود جديد'))),
        ] else
          Text(trf('صالح {0}:{1} دقيقة · ورّيه للكاشير، يمسحه من تطبيق Outly أو يكتب الكود', [mm, ss]), style: Txt.footnote, textAlign: TextAlign.center),
      ],
    );
  }
}

class _Done extends StatelessWidget {
  const _Done();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.accentTint, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Icon(AppIcons.checkmark_seal_fill, size: 44, color: AppColors.accentInk),
          const SizedBox(height: 8),
          Text(tr('انمسح الكود، بالعافية!'), style: Txt.title3),
          Text(trf('ربحت {0} نقطة، وتقييمك على هذا المكان راح يطلع «زيارة مؤكدة».', [(plusPoints(20))]),
              style: Txt.secondary, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// Offer card for horizontal lists.
class OfferCard extends StatelessWidget {
  const OfferCard({super.key, required this.offer, this.width = 260});
  final Offer offer;
  final double width;

  @override
  Widget build(BuildContext context) {
    final place = context.watch<AppState>().placeById(offer.placeId);
    final photos = place?.photos ?? const <String>[];
    return SizedBox(
      width: width,
      child: Tappable(
        label: trf('{0}، {1}', [(offer.title), (place?.name ?? '')]),
        onTap: () => showOfferSheet(context, offer),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 130,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PlaceImage(url: photos.isEmpty ? null : photos.first, fallback: place?.color ?? AppColors.accent, radius: 14),
                  PositionedDirectional(
                    start: 10,
                    bottom: 10,
                    end: 10,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(8)),
                        child: Text(
                          offer.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.onAccent),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Text(place?.name ?? '', style: Txt.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              offer.minPoints > 0 ? trf('من {0} نقطة', [(formatCount(offer.minPoints))]) : tr('لكل الأعضاء'),
              style: Txt.footnote,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────── menu

Future<void> showMenuSheet(BuildContext context, Place place, List<MenuItem> items) {
  repoOf(context).logEvent(place.id, 'menu');
  return showGlassSheet<void>(
    context,
    isScrollControlled: true,
    builder: (_) => _VenueMenu(place: place, items: items.where((i) => i.available).toList()),
  );
}

/// A pinned bar inside a glass sheet: rows blur as they pass beneath it.
class _FrostedBar extends StatelessWidget {
  const _FrostedBar({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRect(
      child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: ColoredBox(color: AppColors.bg.withValues(alpha: .55), child: child)));
}

class _VenueMenu extends StatefulWidget {
  const _VenueMenu({required this.place, required this.items});
  final Place place;
  final List<MenuItem> items;
  @override
  State<_VenueMenu> createState() => _VenueMenuState();
}

class _VenueMenuState extends State<_VenueMenu> {
  String? section;
  String query = '';
  @override
  Widget build(BuildContext context) {
    final sections = widget.items.map((item) => item.section).toSet();
    final results = widget.items
        .where(
          (item) =>
              (section == null || item.section == section) &&
              normalizeArabic('${item.name} ${item.description ?? ""} ${item.section}').contains(query),
        )
        .toList();
    final groups = <String, List<MenuItem>>{};
    for (final item in results) {
      (groups[item.section] ??= []).add(item);
    }
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: .92,
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 10, 12),
                  child: Row(
                    children: [
                      if (widget.place.photos.isNotEmpty) ...[
                        PlaceImage(url: widget.place.photos.first, height: 58, width: 58, radius: 14),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.place.name,
                              style: Txt.footnote,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(isEn ? 'Menu' : 'المنيو', style: Txt.title1),
                          ],
                        ),
                      ),
                      CloseCircleButton(onTap: () => Navigator.pop(context)),
                    ],
                  ),
                ),
              ),
              if (widget.items.isEmpty)
                SliverToBoxAdapter(
                  child: EmptyNote(isEn ? 'This place hasn’t posted a menu yet.' : 'المكان ما نزّل المنيو بعد.'),
                )
              else ...[
                PinnedHeaderSliver(
                  child: _FrostedBar(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                          child: TextField(
                            onChanged: (value) => setState(() => query = normalizeArabic(value)),
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              hintText: isEn ? 'Search the menu' : 'دَوّر بالمنيو',
                              isDense: true,
                            ),
                          ),
                        ),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              for (final name in <String?>[null, ...sections])
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(end: 7),
                                  child: ChoiceChip(
                                    shape: const StadiumBorder(),
                                    showCheckmark: false,
                                    selected: section == name,
                                    selectedColor: AppColors.accent,
                                    label: Text(
                                      name ?? (isEn ? 'All' : 'الكل'),
                                      style: TextStyle(color: section == name ? Colors.white : AppColors.label),
                                    ),
                                    onSelected: (_) => setState(() => section = name),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  sliver: SectionReveal(key: ValueKey(section), sliver: true, child: SliverList.list(
                    children: [
                      if (results.isEmpty) EmptyNote(isEn ? 'No matching items' : 'ماكو أصناف مطابقة'),
                      for (final group in groups.entries) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(group.key, style: Txt.title3),
                        ),
                        for (final item in group.value) MenuRow(item: item),
                      ],
                      const SizedBox(height: 14),
                      Text(
                        isEn
                            ? 'Prices are provided by the venue and may change.'
                            : 'الأسعار من المكان وممكن تتغير.',
                        style: Txt.footnote,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  )),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class MenuRow extends StatelessWidget {
  const MenuRow({super.key, required this.item, this.onEdit, this.onDelete});
  final VoidCallback? onEdit;
  final MenuItem item;
  final VoidCallback? onDelete;
  @override
  Widget build(BuildContext context) {
    final photo = item.photoUrl;
    final price = item.price;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: panel(),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          if (photo != null && photo.isNotEmpty) ...[
            PlaceImage(url: photo, width: 74, height: 80, radius: 12),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (item.popular)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xffeefaa1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isEn ? 'Popular' : 'الأكثر طلباً',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black),
                    ),
                  ),
                Text(item.name, style: Txt.headline),
                if (item.description?.isNotEmpty == true) Text(item.description!, style: Txt.footnote),
                if (price != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Text(
                      isEn ? '${formatCount(price)} IQD' : formatIqd(price),
                      style: Txt.subhead.copyWith(fontWeight: FontWeight.w700, color: AppColors.accentInk),
                    ),
                  ),
              ],
            ),
          ),
          if (onEdit != null)
            IconButton(
                tooltip: isEn ? 'Edit ${item.name}' : 'عدّل ${item.name}',
                icon: Icon(AppIcons.pencil, size: 19, color: AppColors.accentInk),
                onPressed: onEdit),
          if (onDelete != null)
            Tappable(
              label: trf('احذف {0}', [item.name]),
              onTap: onDelete,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(AppIcons.trash, size: 18, color: AppColors.danger),
              ),
            ),
        ],
      ),
    );
  }
}

const _balyAppStore = 'https://apps.apple.com/iq/app/id1590560595';
const _balyWeb = 'https://baly.iq';

/// Copies the address and opens Baly (Baghdad's ride app), where the guest pastes it.
Future<void> showTaxiSheet(BuildContext context, Place place) async {
  repoOf(context).logEvent(place.id, 'taxi');
  final address = trf('{0}، {1}، بغداد', [(place.name), (place.area)]);
  final choice = await showCupertinoModalPopup<String>(
    context: context,
    builder: (ctx) => CupertinoActionSheet(
      title: Text(trf('تكسي لـ{0}', [(place.name)])),
      message: Text(tr('ننسخ العنوان حتى تلصقه بتطبيق التكسي')),
      actions: [
        CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx, 'baly'), child: Text(tr('افتح Baly'))),
        CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx, 'copy'), child: Text(tr('انسخ العنوان بس'))),
      ],
      cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx), child: Text(tr('إلغاء'))),
    ),
  );
  if (choice == null || !context.mounted) return;
  await Clipboard.setData(ClipboardData(text: place.hasLocation ? '$address — ${place.lat}, ${place.lng}' : address));
  if (!context.mounted) return;
  if (choice == 'copy') {
    toast(context, tr('نسخنا العنوان'));
    return;
  }
  final ios = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  final ok = await launchUrl(Uri.parse(ios ? _balyAppStore : _balyWeb), mode: LaunchMode.externalApplication);
  if (context.mounted) toast(context, ok ? tr('نسخنا العنوان، الصقه بالتطبيق') : tr('نسخنا العنوان'));
}


// ─────────────────────────────────────────────────────────────── events

/// "الليلة · 10 بالليل", "باچر · 9:30 بالليل", "السبت · 6 المسا".
String eventWhen(DateTime d) {
  final days = dateOnly(d).difference(dateOnly(DateTime.now())).inDays;
  final day = days == 0 ? (d.hour >= 17 ? tr('الليلة') : tr('اليوم')) : (days == 1 ? tr('باچر') : weekdayName(d));
  return '$day · ${clockWords('${d.hour}:${d.minute}')}';
}

class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event});
  final CityEvent event;

  @override
  Widget build(BuildContext context) {
    final place = context.watch<AppState>().placeById(event.placeId);
    final photos = place?.photos ?? const <String>[];
    return Tappable(
      label: trf('{0}، {1}، {2}', [(event.title), (eventWhen(event.startsAt)), (place?.name ?? '')]),
      onTap: place == null ? null : () => context.push('/place/${place.id}'),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.separator),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 108,
              height: 118,
              child: PlaceImage(url: photos.isEmpty ? null : photos.first, fallback: place?.color ?? AppColors.fill),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(event.kind.icon, size: 14, color: AppColors.accentInk),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            eventWhen(event.startsAt),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.accentInk),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(event.title, style: Txt.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(place?.name ?? '', style: Txt.footnote, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 6),
                    if (place != null && place.acceptsBookings)
                      Tappable(
                        label: trf('احجز مكان لـ{0}', [(event.title)]),
                        onTap: () async {
                          final ok = await showBookingSheet(context, place, day: baghdadTime(event.startsAt), note: trf('للـ{0}: {1}', [(event.kind.label), (event.title)]));
                          if (ok == true && context.mounted) toast(context, tr('انرسل طلب الحجز'));
                        },
                        child: Container(
                          height: 32,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: AppColors.label, borderRadius: BorderRadius.circular(16)),
                          child: Text(tr('احجز مكان'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.onLabel)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// ─────────────────────────────────────────────────────────────── friends

/// Follow someone by the 6-letter code they see in their account.
Future<bool?> showAddFriendSheet(BuildContext context) async {
  if (!await requireSignIn(context) || !context.mounted) return null;
  return showAppSheet<bool>(context, title: tr('ضيف صديق'), builder: (_) => const _AddFriendForm());
}

class _AddFriendForm extends StatefulWidget {
  const _AddFriendForm();

  @override
  State<_AddFriendForm> createState() => _AddFriendFormState();
}

class _AddFriendFormState extends State<_AddFriendForm> {
  final _code = TextEditingController();
  Friend? _found;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final code = _code.text.trim().toUpperCase();
    if (code.length != 6) return;
    setState(() {
      _busy = true;
      _error = null;
      _found = null;
    });
    try {
      final repo = repoOf(context);
      final f = await repo.findByFriendCode(code);
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (f == null) {
          _error = tr('ما لگينا أحد بهالكود');
        } else if (f.id == repo.currentUser?.id) {
          _error = tr('هذا كودك إنت');
        } else {
          _found = f;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      if (mounted) toastError(context, e);
    }
  }

  Future<void> _follow(Friend f) async {
    setState(() => _busy = true);
    try {
      await repoOf(context).follow(f.id);
      HapticFeedback.mediumImpact();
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
    final f = _found;
    final mine = context.watch<AppState>().profile?.friendCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('اكتب كود صديقك. يلگاه بحسابي ← ربعي.'), style: Txt.secondary),
        const SizedBox(height: 12),
        TextField(
          controller: _code,
          autofocus: true,
          textDirection: TextDirection.ltr,
          textCapitalization: TextCapitalization.characters,
          maxLength: 6,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 4),
          decoration: const InputDecoration(hintText: 'AB12CD'),
          onChanged: (v) {
            if (v.trim().length == 6) _find();
          },
          onSubmitted: (_) => _find(),
        ),
        if (_busy) const Padding(padding: EdgeInsets.all(12), child: CupertinoActivityIndicator()),
        if (_error != null) Text(_error!, style: TextStyle(fontSize: 15, color: AppColors.danger)),
        if (f != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Avatar(name: f.name, size: 44),
              const SizedBox(width: 12),
              Expanded(child: Text(f.name, style: Txt.headline)),
              Text(trf('{0} نقطة', [(formatCount(f.points))]), style: Txt.footnote),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: _busy ? null : () => _follow(f), child: Text(trf('تابع {0}', [(f.name)]))),
        ],
        if (mine != null) ...[
          const SizedBox(height: 20),
          Text(trf('كودك إنت: {0}', [mine]), style: Txt.footnote, textAlign: TextAlign.center),
        ],
      ],
    );
  }
}

