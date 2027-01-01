import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/l10n/copy.dart';
import 'package:yalla_netla3/l10n/tr.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/screens/venue/editor.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

/// Edit mode: the app's owner sees every page as a guest does, with lime edit
/// buttons in place. Guests never see any of this (see [AppState.editing]).
const editLime = Color(0xffe4f58a);
const editInk = Color(0xff001a78);

/// A lime button that exists only in edit mode, so it is never taken for the guest's own.
class EditPill extends StatelessWidget {
  const EditPill(this.label, this.onTap, {super.key, this.icon = AppIcons.pencil, this.danger = false});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) => Tappable(
      label: label,
      onTap: onTap,
      child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Container(
              constraints: const BoxConstraints(minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                  color: danger ? const Color(0xffffe1dc) : editLime, borderRadius: BorderRadius.circular(18)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 16, color: danger ? const Color(0xff9c1f10) : editInk),
                const SizedBox(width: 6),
                Flexible(
                    child: Text(label,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: danger ? const Color(0xff9c1f10) : editInk))),
              ]))));
}

/// The strip above the whole app while the owner walks through it.
class TourStrip extends StatelessWidget {
  const TourStrip({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final touring = context.select<AppState, bool>((a) => a.touring);
    final editing = context.select<AppState, bool>((a) => a.editing);
    final mq = MediaQuery.of(context);
    final strip = mq.padding.top + 48;
    // The same tree with and without the strip, so the open pages keep their state.
    return Column(children: [
      if (touring)
        AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: Material(
                color: editInk,
                child: Container(
                    height: strip,
                    padding: EdgeInsetsDirectional.only(top: mq.padding.top, start: 14, end: 4),
                    child: Row(children: [
                      Expanded(
                          child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(isEn ? 'Edit mode' : 'وضع التعديل',
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700))))),
                      for (final (edit, label) in [
                        (false, isEn ? 'As a guest' : 'كزبون'),
                        (true, isEn ? 'Edit' : 'تعديل')
                      ])
                        Tappable(
                            label: label,
                            selected: editing == edit,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              context.read<AppState>().setTour(edit: edit);
                            },
                            child: SizedBox(
                                height: 48,
                                child: Center(
                                    child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                        decoration: BoxDecoration(
                                            color: editing == edit ? editLime : null,
                                            borderRadius: BorderRadius.circular(16)),
                                        child: Text(label,
                                            textScaler: TextScaler.noScaling,
                                            style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: editing == edit ? editInk : Colors.white)))))),
                      IconButton(
                          // No tooltip: the strip is above the overlay that would show it.
                          icon: Icon(AppIcons.xmark,
                              size: 17, color: Colors.white, semanticLabel: isEn ? 'Leave edit mode' : 'اطلع من وضع التعديل'),
                          onPressed: () => context.read<AppState>().setTour(on: false)),
                    ])))),
      Expanded(
          key: const ValueKey('app'),
          child: MediaQuery(
              data: touring
                  ? mq.copyWith(
                      size: Size(mq.size.width, mq.size.height - strip),
                      padding: mq.padding.copyWith(top: 0),
                      viewPadding: mq.viewPadding.copyWith(top: 0))
                  : mq,
              child: child)),
    ]);
  }
}

/// The way into edit mode from the administration page.
class TourCard extends StatelessWidget {
  const TourCard({super.key});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: FilledButton.icon(
          style: FilledButton.styleFrom(
              backgroundColor: editLime, foregroundColor: editInk, minimumSize: const Size(0, 52)),
          icon: const Icon(AppIcons.pencil, size: 20),
          label: Text(isEn ? 'Edit the app in place' : 'عدّل التطبيق من داخله'),
          onPressed: () {
            context.read<AppState>().setTour(on: true);
            context.go('/');
          }));
}

// ───────────────────────────────────────────────────────────────── texts

/// One text in two languages in the edit form.
class TextEntry {
  TextEntry(this.label, this.arDefault, this.enDefault, {String? ar, String? en, this.lines = 1, this.max = 200})
      : ar = TextEditingController(text: ar ?? arDefault),
        en = TextEditingController(text: en ?? enDefault);
  final String label, arDefault, enDefault;
  final int lines, max;
  final TextEditingController ar, en;

  String? _own(TextEditingController c, String shipped) {
    final t = c.text.trim();
    return t.isEmpty || t == shipped.trim() ? null : t;
  }

  /// What the owner wrote, or null when it is the shipped text.
  String? get arText => _own(ar, arDefault);
  String? get enText => _own(en, enDefault);
}

/// A form for [entries]; [save] writes them into the settings.
Future<void> editTextEntries(BuildContext context, String title, List<TextEntry> entries,
    void Function(Map<String, dynamic> settings) save) async {
  final ok = await showAppSheet<bool>(context, title: title, builder: (_) => _TextsForm(entries, save));
  if (ok == true && context.mounted) toast(context, isEn ? 'Saved' : 'انحفظ');
}

class _TextsForm extends StatefulWidget {
  const _TextsForm(this.entries, this.save);
  final List<TextEntry> entries;
  final void Function(Map<String, dynamic>) save;
  @override
  State<_TextsForm> createState() => _TextsFormState();
}

class _TextsFormState extends State<_TextsForm> {
  @override
  void dispose() {
    for (final e in widget.entries) {
      e.ar.dispose();
      e.en.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
            isEn
                ? 'Arabic first, then English. Empty a field to bring back the original text.'
                : 'العربي أول، وجوه الإنگليزي. إذا فرّغت الخانة يرجع النص الأصلي.',
            style: Txt.footnote),
        for (final (i, e) in widget.entries.indexed) ...[
          FieldLabel(e.label, top: i == 0 ? 12 : 18),
          LanguageFields(e),
        ],
        const SizedBox(height: 18),
        SaveButton(() => context.read<AppState>().saveSettings(widget.save)),
      ]);
}

/// The Arabic field above the English one.
class LanguageFields extends StatelessWidget {
  const LanguageFields(this.entry, {super.key});
  final TextEntry entry;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (c, hint, dir) in [
          (entry.ar, entry.arDefault, TextDirection.rtl),
          (entry.en, entry.enDefault, TextDirection.ltr)
        ])
          Padding(
              padding: EdgeInsets.only(top: c == entry.en ? 8 : 0),
              child: TextField(
                  controller: c,
                  textDirection: dir,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: entry.max,
                  decoration: InputDecoration(
                      counterText: '',
                      hintTextDirection: dir,
                      hintText: hint.isEmpty ? (dir == TextDirection.rtl ? 'بالعربي' : 'English') : hint))),
      ]);
}

/// Saves, then closes its sheet with `true`. Shows the error and keeps the form when it fails.
class SaveButton extends StatefulWidget {
  const SaveButton(this.save, {super.key, this.label});
  final Future<void> Function() save;
  final String? label;
  @override
  State<SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<SaveButton> {
  bool _busy = false;
  @override
  Widget build(BuildContext context) => FilledButton(
      style: FilledButton.styleFrom(backgroundColor: AppColors.accent, foregroundColor: Colors.white),
      onPressed: _busy
          ? null
          : () async {
              setState(() => _busy = true);
              try {
                await widget.save();
                if (context.mounted) Navigator.of(context).pop(true);
              } catch (e) {
                if (context.mounted) {
                  setState(() => _busy = false);
                  toastError(context, e);
                }
              }
            },
      child: Text(_busy ? tr('جاري الحفظ…') : widget.label ?? tr('احفظ')));
}

bool _opening = false;

/// Loads the saved settings before a form opens on them. False when they could not be
/// loaded, or a form is already on its way.
Future<bool> freshSettings(BuildContext context) async {
  if (_opening) return false;
  _opening = true;
  try {
    await context.read<AppState>().reloadSettings();
    return context.mounted;
  } catch (e) {
    if (context.mounted) toastError(context, e);
    return false;
  } finally {
    _opening = false;
  }
}

/// «عدّل النصوص» for the texts of a page (see [copyTexts]). Nothing outside edit mode.
class EditTexts extends StatelessWidget {
  const EditTexts(this.prefix, {super.key, this.more, this.label});
  final String prefix;
  final String? more, label;

  @override
  Widget build(BuildContext context) {
    if (!context.select<AppState, bool>((a) => a.editing)) return const SizedBox.shrink();
    final title = label ?? (isEn ? 'Edit this page’s texts' : 'عدّل نصوص الصفحة');
    return Align(
        alignment: AlignmentDirectional.centerStart,
        child: EditPill(title, () async {
          if (!await freshSettings(context) || !context.mounted) return;
          final entries = {
            for (final MapEntry(:key, value: (name, ar, en)) in copyTexts.entries)
              if (key.startsWith(prefix) || (more != null && key.startsWith(more!)))
                key: switch (copyOverrides[key]) {
                  final Map saved =>
                    TextEntry(name, ar, en, ar: saved['ar'] as String?, en: saved['en'] as String?),
                  _ => TextEntry(name, ar, en)
                }
          };
          await editTextEntries(context, title, entries.values.toList(), (settings) {
            final texts = settings['texts'] is Map
                ? Map<String, dynamic>.from(settings['texts'] as Map)
                : <String, dynamic>{};
            for (final MapEntry(:key, value: e) in entries.entries) {
              if (e.arText == null && e.enText == null) {
                texts.remove(key);
              } else {
                texts[key] = {'ar': e.arText, 'en': e.enText};
              }
            }
            settings['texts'] = texts;
          });
        }));
  }
}

// ──────────────────────────────────────────────────────────────── places

/// Everything the owner can do with a place, from any card or from its own page.
List<({IconData icon, String label, bool danger, Future<void> Function() run})> _placeTools(
    BuildContext context, Place p) {
  final app = context.read<AppState>();
  return [
    (
      icon: AppIcons.pencil,
      label: isEn ? 'Info and photos' : 'المعلومات والصور',
      danger: false,
      run: () => editVenue(context, p)
    ),
    (
      icon: AppIcons.calendar,
      label: isEn ? 'Bookings, offers, menu' : 'الحجوزات والعروض والمنيو',
      danger: false,
      run: () => context.push<void>('/owner?venue=${Uri.encodeQueryComponent(p.id)}')
    ),
    (
      icon: p.featured ? Icons.star_rounded : Icons.star_outline_rounded,
      label: p.featured ? (isEn ? 'Stop featuring' : 'شيله من المميز') : (isEn ? 'Feature it' : 'خليه مميز'),
      danger: false,
      run: () async {
        await app.repo.adminSetPlaceFlags(p.id, featured: !p.featured);
        await app.refreshPlaces();
      }
    ),
    (
      icon: AppIcons.eye_slash,
      label: isEn ? 'Hide from the app' : 'اخفيه من التطبيق',
      danger: true,
      run: () async {
        if (!await confirmDestructive(context,
            title: isEn ? 'Hide ${p.name}?' : 'تخفي «${p.name}»؟',
            message: isEn
                ? 'Guests will not see it. Bring it back from the end of the home page.'
                : 'ما يطلع للزباين. ترجّعه من آخر الصفحة الرئيسية، «الأماكن المخفية».',
            action: isEn ? 'Hide' : 'اخفيه')) return;
        await app.repo.adminSetPlaceFlags(p.id, active: false);
        await app.refreshPlaces();
      }
    ),
  ];
}

Future<void> _run(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } catch (e) {
    if (context.mounted) toastError(context, e);
  }
}

/// The owner's tools at the top of a place's page.
class PlaceTools extends StatelessWidget {
  const PlaceTools(this.place, {super.key});
  final Place place;
  @override
  Widget build(BuildContext context) => !context.select<AppState, bool>((a) => a.editing)
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 8, children: [
            for (final t in _placeTools(context, place))
              EditPill(t.label, () => _run(context, t.run), icon: t.icon, danger: t.danger)
          ]));
}

/// Takes the place of the save button on a card while editing.
class EditPlaceButton extends StatelessWidget {
  const EditPlaceButton(this.place, {super.key});
  final Place place;
  @override
  Widget build(BuildContext context) => IconButton(
      tooltip: isEn ? 'Edit ${place.name}' : 'عدّل ${place.name}',
      style: IconButton.styleFrom(
          minimumSize: const Size.square(44),
          padding: EdgeInsets.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      icon: const CircleAvatar(
          radius: 16, backgroundColor: editLime, child: Icon(AppIcons.pencil, size: 17, color: editInk)),
      onPressed: () async {
        final picked = await showAppSheet<Future<void> Function()>(context,
            title: place.name,
            builder: (c) => Column(children: [
                  for (final t in _placeTools(context, place))
                    ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(t.icon, color: t.danger ? AppColors.danger : AppColors.accentInk),
                        title: Text(t.label,
                            style: Txt.callout.copyWith(color: t.danger ? AppColors.danger : AppColors.label)),
                        onTap: () => Navigator.pop(c, t.run))
                ]));
        if (picked != null && context.mounted) await _run(context, picked);
      });
}

/// A searchable list of the live places.
Future<Place?> pickPlace(BuildContext context, {Set<String> without = const {}}) =>
    showAppSheet<Place>(context,
        title: isEn ? 'Choose a place' : 'اختار مكان', builder: (_) => _PlacePicker(without));

class _PlacePicker extends StatefulWidget {
  const _PlacePicker(this.without);
  final Set<String> without;
  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final found = context
        .watch<AppState>()
        .places
        .where((p) => !widget.without.contains(p.id) && normalizeArabic('${p.name} ${p.area}').contains(_query))
        .toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
          decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search), hintText: isEn ? 'Name or area' : 'الاسم أو المنطقة'),
          onChanged: (v) => setState(() => _query = normalizeArabic(v))),
      const SizedBox(height: 8),
      if (found.isEmpty) EmptyNote(isEn ? 'No matching place' : 'ماكو مكان بهالاسم'),
      for (final p in found)
        ListTile(
            contentPadding: EdgeInsets.zero,
            leading: PlaceImage(url: p.photos.firstOrNull, fallback: p.color, width: 46, height: 46, radius: 10),
            title: Text(p.name, style: Txt.callout),
            subtitle: Text(p.area, style: Txt.footnote),
            onTap: () => Navigator.pop(context, p)),
    ]);
  }
}

/// The places guests do not see, each with a button that brings it back.
Future<void> showHiddenPlaces(BuildContext context) => showAppSheet<void>(context,
    title: isEn ? 'Hidden places' : 'الأماكن المخفية', builder: (_) => const _HiddenPlaces());

class _HiddenPlaces extends StatefulWidget {
  const _HiddenPlaces();
  @override
  State<_HiddenPlaces> createState() => _HiddenPlacesState();
}

class _HiddenPlacesState extends State<_HiddenPlaces> {
  late Future<List<Place>> _places = repoOf(context).hiddenPlaces();
  final _busy = <String>{};

  Future<void> _show(Place p) async {
    if (!_busy.add(p.id)) return;
    setState(() {});
    final app = context.read<AppState>();
    try {
      await app.repo.adminSetPlaceFlags(p.id, active: true);
      await app.refreshPlaces();
      if (mounted) {
        toast(context, isEn ? '${p.name} is back in the app' : 'رجع «${p.name}» للتطبيق');
        setState(() => _places = app.repo.hiddenPlaces());
      }
    } catch (e) {
      if (mounted) toastError(context, e);
    } finally {
      if (mounted) setState(() => _busy.remove(p.id));
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
      future: _places,
      builder: (context, snap) {
        if (snap.hasError) {
          return ErrorRetry(
              message: friendlyError(snap.error!),
              onRetry: () => setState(() => _places = repoOf(context).hiddenPlaces()));
        }
        final list = snap.data;
        if (list == null) {
          return const Padding(
              padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator.adaptive()));
        }
        if (list.isEmpty) return EmptyNote(isEn ? 'No hidden places.' : 'ماكو أماكن مخفية.');
        return Column(children: [
          for (final p in list)
            ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.name, style: Txt.callout),
                subtitle: Text(p.area, style: Txt.footnote),
                trailing: EditPill(
                    isEn ? 'Show' : 'رجّعه', _busy.contains(p.id) ? null : () => _show(p),
                    icon: AppIcons.eye))
        ]);
      });
}
