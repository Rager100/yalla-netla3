import '../../widgets/glass_surface.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:yalla_netla3/widgets/outly.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:yalla_netla3/widgets/discovery.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';

import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

class _Msg {
  _Msg.user(this.text)
      : fromUser = true,
        places = const [],
        events = const [],
        query = null;
  _Msg.bot(this.text, {this.places = const [], this.events = const []}) : fromUser = false;

  final bool fromUser;
  final String text;
  final List<Place> places;
  final List<CityEvent> events;

  /// The question this answers, so «شي ثاني» can ask it again without these places.
  String? query;
  final DateTime at = DateTime.now();
  bool? liked;
}

List<(IconData, String)> get _suggestions => [
      (Icons.local_cafe_outlined, tr('اريد كافيه هادي بيه واي فاي ومفتوح هسة')),
      (Icons.sports_soccer, tr('وين أشوف المباراة؟')),
      (Icons.restaurant_outlined, tr('عشاء عائلي بالكرادة بيه باركينگ')),
      (Icons.people_outline, tr('مكان رخيص للربع بيه أرگيلة')),
    ];

/// "اسأل Outly": plain-language search. Uses Claude through the `ask`
/// Edge Function when it is set up, and understands common requests offline.
class AskScreen extends StatefulWidget {
  const AskScreen({super.key});

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [
    _Msg.bot(tr('هلا! گلّي شنو تدوّر عليه: نوع المكان، المنطقة، وشنو يهمك (واي فاي، عوائل، مفتوح هسة…).')),
  ];
  final _last = GlobalKey();
  bool _thinking = false;
  LatLng? _me;

  @override
  void initState() {
    super.initState();
    _findMe();
  }

  /// Distances on the cards, only when location was already allowed on the map.
  Future<void> _findMe() async {
    try {
      final perm = await Geolocator.checkPermission();
      if (perm != LocationPermission.always && perm != LocationPermission.whileInUse) return;
      final pos = await Geolocator.getLastKnownPosition();
      if (pos != null && mounted) setState(() => _me = LatLng(pos.latitude, pos.longitude));
    } catch (_) {
      // no location on this device: the cards show the area instead
    }
  }

  Future<void> _like(_Msg m) async {
    if (!await requireSignIn(context) || !mounted) return;
    final app = context.read<AppState>();
    final p = m.places.first;
    HapticFeedback.lightImpact();
    try {
      if (!app.favorites.contains(p.id)) await app.toggleFavorite(p.id);
      if (!mounted) return;
      setState(() => m.liked = true);
      toast(context, isEn ? '${p.name} is in your saved places' : 'حفظنا ${p.name} بالمفضلة');
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  void _another(_Msg m) {
    if (_thinking || m.query == null) return;
    setState(() => m.liked = false);
    final seen = {
      for (final old in _msgs)
        if (old.query == m.query) ...old.places.map((p) => p.id)
    };
    _send(m.query!, not: seen, shown: isEn ? 'Something else, please' : 'أريد شي ثاني');
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  void _toEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  /// Shows an answer from its first line: the cards under it are for scrolling.
  void _toAnswer() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _last.currentContext;
      if (c == null) return _toEnd();
      Scrollable.ensureVisible(c, alignment: 0.02, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  Map<String, dynamic> _brief(Place p, DateTime now) => {
        'id': p.id,
        'name': p.name,
        'area': p.area,
        'category': p.category.name,
        'type': p.typeLabel,
        'rating': p.rating,
        'open_now': openStatus(p.hours, now).isOpen,
        'hours_today':
            p.hours[now.weekday] == null ? null : '${p.hours[now.weekday]!.$1}-${p.hours[now.weekday]!.$2}',
        'amenities': [for (final a in p.amenities) a.label],
        'wifi_mbps': p.wifiMbps,
        'price_per_person_iqd': p.pricePerPerson,
        'suits': [for (final m in p.moods) m.audience],
        'tags': p.tags,
      };

  Future<void> _send(String text, {Set<String> not = const {}, String? shown}) async {
    final q = text.trim();
    if (q.isEmpty || _thinking) return;
    _input.clear();
    setState(() {
      _msgs.add(_Msg.user(shown ?? q));
      _thinking = true;
    });
    _toEnd();

    final app = context.read<AppState>();
    final repo = repoOf(context);
    final now = DateTime.now();
    final all = not.isEmpty ? app.places : app.places.where((p) => !not.contains(p.id)).toList();
    _Msg answer;

    final wantsEvents = normalizeArabic(q).contains(RegExp('مباراه|ماتش|الكلاسيكو|حفله|فعاليه|فعاليات|طرب'));
    final viewer = app.viewerId;
    final allow = app.signedIn &&
        await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                        title:
                            Text(isEn ? 'Use Claude for this question?' : 'تريد تستخدم Claude لهذا السؤال؟'),
                        content: Text(isEn
                            ? 'Outly will send your question and venue information via Supabase to Anthropic to suggest places. Avoid personal details. You can search on your device instead.'
                            : 'راح نرسل سؤالك ومعلومات الأماكن عبر Supabase إلى Anthropic حتى يقترحلك أماكن. تجنّب كتابة معلومات شخصية. تگدر تختار البحث على جهازك.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: Text(isEn ? 'Search on device' : 'بحث على الجهاز')),
                          FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: Text(isEn ? 'Allow once' : 'سماح مرة واحدة'))
                        ])) ==
            true;
    if (!mounted) return;
    final ai = allow && app.signedIn && viewer == app.viewerId
        ? await repo.askAssistant(q, [for (final p in all) _brief(p, now)])
        : null;
    if (ai != null) {
      final byId = {for (final p in all) p.id: p};
      answer =
          _Msg.bot(ai.reply, places: ai.placeIds.map((id) => byId[id]).whereType<Place>().take(4).toList());
    } else if (wantsEvents) {
      final e =
          app.events.where((e) => e.kind == EventKind.match || !q.contains(tr('مباراة'))).take(3).toList();
      answer = e.isEmpty
          ? _Msg.bot(tr('ما عدنا فعاليات مسجلة هالأسبوع. جرّب «كافيه بيه شاشة مباريات».'))
          : _Msg.bot(tr('هذني الجاي:'), events: e);
    } else {
      final parsed = parseAsk(q, all.map((p) => p.area).toSet());
      final hits = textMatches(all, q);
      final kind = kindMatches(all, q);
      if (kind.isNotEmpty) {
        // «سينما», "padel": only that kind of place, then the other wishes.
        parsed.category = null;
        final fit = parsed.isEmpty ? kind.take(4).toList() : answerAsk(kind, parsed, now).places;
        answer = _Msg.bot(tr('هذني أقرب أماكن لسؤالك:'), places: fit.isEmpty ? kind.take(4).toList() : fit);
      } else if (parsed.isEmpty) {
        // Nothing we parse (a name, a dish, a general "suggest something"): search the text, else suggest.
        answer = hits.isNotEmpty
            ? _Msg.bot(tr('هذني أقرب أماكن لسؤالك:'), places: hits.take(4).toList())
            : _Msg.bot(tr('ما لگيت شي يطابق سؤالك بالضبط، بس هذني من أحسن الأماكن المفتوحة هسة:'),
                places: topPicks(all, now));
      } else if (hits.isNotEmpty && parsed.category == null && parsed.area == null) {
        // "وين أكل مندي بيه باركينگ": the dish names the place better than the filters alone.
        final filtered = answerAsk(hits, parsed, now);
        answer = _Msg.bot(tr('هذني أقرب أماكن لسؤالك:'),
            places: (filtered.places.isNotEmpty ? filtered.places : hits.take(4)).toList());
      } else {
        final found = answerAsk(all, parsed, now);
        final wanted = [
          if (parsed.category != null) parsed.category!.singular,
          if (parsed.area != null) trf('ب{0}', [(parsed.area)]),
          for (final a in parsed.amenities) a.label,
          if (parsed.mood != null) trf('يناسب {0}', [(parsed.mood!.audience)]),
          if (parsed.openNow) tr('مفتوح هسة'),
          if (parsed.cheap) tr('رخيص'),
        ].join(' · ');
        final lead = found.places.isEmpty
            ? trf('ما لگيت مكان يناسب: {0}', [wanted])
            : found.relaxed
                ? trf('دوّرت على: {0}.\nما لگيت مكان بكل هذني، بس هذني أقرب شي:', [wanted])
                : trf('دوّرت على: {0}.\nلگيتلك {1}:', [wanted, (countLabel(found.places.length))]);
        answer = _Msg.bot(lead, places: found.places);
      }
    }
    if (!mounted) return;
    answer.query = q;
    setState(() {
      _msgs.add(answer);
      _thinking = false;
    });
    _toAnswer();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final available = MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom;
    final compact = available < 280;
    return Scaffold(
      body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (!compact)
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14), child: OutlyHeader(back: _close)),
              Expanded(
                child: ListView(
                  controller: _scroll,
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  children: [
                    OutlyTitle(
                        isEn ? 'Ask Outly' : 'اسأل Outly',
                        isEn
                            ? 'Personalized recommendations in Baghdad — cafés, restaurants, activities, and more.'
                            : 'اقتراحات تناسبك ببغداد، من كافيهات ومطاعم إلى فعاليات وأكثر.'),
                    SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                          for (final s in _suggestions)
                            Padding(
                                padding: const EdgeInsetsDirectional.only(end: 7),
                                child: Tappable(
                                    onTap: _thinking ? null : () => _send(s.$2),
                                    child: Container(
                                        height: 56,
                                        constraints: const BoxConstraints(maxWidth: 190),
                                        padding: const EdgeInsets.symmetric(horizontal: 14),
                                        decoration: glassBox(radius: 28, lifted: false),
                                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                                          Icon(s.$1, size: 22, color: AppColors.accentInk),
                                          const SizedBox(width: 10),
                                          Flexible(
                                              child: Text(s.$2,
                                                  style: const TextStyle(fontSize: 13.5, height: 1.25),
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis)),
                                        ]))))
                        ])),
                    const SizedBox(height: 14),
                    for (final m in _msgs)
                      _Bubble(key: identical(m, _msgs.last) ? _last : null, msg: m, me: _me, onLike: () => _like(m), onAnother: () => _another(m)),
                    if (_thinking)
                      const Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Padding(padding: EdgeInsets.all(12), child: CupertinoActivityIndicator()),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(14, 8, 14, 8 + bottom),
                child: GlassSurface(
                    child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _input,
                                textInputAction: TextInputAction.send,
                                onSubmitted: _send,
                                minLines: 1,
                                maxLines: compact
                                    ? 1
                                    : available < 420
                                        ? 2
                                        : 4,
                                decoration: InputDecoration(
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  prefixIcon: Icon(Icons.auto_awesome, color: lime),
                                  hintText: isEn ? 'Ask Outly anything…' : 'اسأل Outly…',
                                  contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ValueListenableBuilder<TextEditingValue>(
                                valueListenable: _input,
                                builder: (_, value, __) {
                                  final enabled = !_thinking && value.text.trim().isNotEmpty;
                                  return Tappable(
                                    label: tr('إرسال'),
                                    onTap: enabled ? () => _send(_input.text) : null,
                                    child: AnimatedContainer(
                                      duration: MediaQuery.disableAnimationsOf(context)
                                          ? Duration.zero
                                          : const Duration(milliseconds: 180),
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                          color: enabled ? AppColors.accent : AppColors.chevron,
                                          shape: BoxShape.circle),
                                      child: Icon(Icons.send_outlined, color: Colors.white, size: 20),
                                    ),
                                  );
                                }),
                          ],
                        ))),
              ),
            ],
          )),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.msg, required this.me, required this.onLike, required this.onAnother});
  final _Msg msg;
  final LatLng? me;
  final VoidCallback onLike, onAnother;

  @override
  Widget build(BuildContext context) {
    final user = msg.fromUser;
    final first = msg.places.isEmpty ? null : msg.places.first;
    final time = formatTime12('${msg.at.hour}:${msg.at.minute.toString().padLeft(2, '0')}');
    final bubble = Container(
        padding: const EdgeInsets.fromLTRB(16, 11, 16, 9),
        decoration: glassBox(radius: 22, color: user ? AppColors.accent : null, lifted: false),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(msg.text,
              style: TextStyle(fontSize: 16, height: 1.45, color: user ? Colors.white : AppColors.label)),
          const SizedBox(height: 3),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(time,
                style: Txt.caption.copyWith(fontSize: 11, color: user ? Colors.white70 : AppColors.secondary)),
            if (user) ...[const SizedBox(width: 4), const Icon(Icons.done_all, size: 14, color: lime)],
          ]),
        ]));
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: user ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (user)
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 300), child: bubble)
          else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                  width: 36,
                  height: 36,
                  decoration: glassBox(radius: 18, color: AppColors.accent, lifted: false),
                  child: const Icon(Icons.auto_awesome, size: 18, color: Colors.white)),
              const SizedBox(width: 8),
              Flexible(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 330), child: bubble)),
            ]),
          for (final p in msg.places)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 10, start: 44),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Container(
                  decoration: glassBox(radius: 24),
                  clipBehavior: Clip.antiAlias,
                  child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                      onTap: () => context.push('/place/${p.id}'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Stack(children: [
                          PlaceImage(
                              url: p.photos.firstOrNull,
                              fallback: p.color,
                              width: double.infinity,
                              height: p.photos.isEmpty ? 96 : 150),
                          if (p.photos.isEmpty)
                            Positioned.fill(child: Icon(p.category.icon, size: 34, color: AppColors.accentInk)),
                          PositionedDirectional(top: 6, end: 6, child: HeartButton(place: p, size: 40))
                        ]),
                        Padding(
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Text(p.name, style: Txt.title3, maxLines: 1, overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 4),
                              Row(children: [
                                Icon(Icons.star_rounded, size: 18, color: AppColors.star),
                                Text(
                                    p.reviewCount == 0
                                        ? (isEn ? ' New' : ' جديد')
                                        : ' ${p.rating.toStringAsFixed(1)} (${formatCount(p.reviewCount)})',
                                    style: Txt.footnote),
                                Container(
                                    width: 1,
                                    height: 13,
                                    margin: const EdgeInsets.symmetric(horizontal: 8),
                                    color: AppColors.chevron),
                                Icon(Icons.location_on_outlined, size: 16, color: AppColors.accentInk),
                                const SizedBox(width: 2),
                                Expanded(
                                    child: Text(venueDistance(p, me),
                                        style: Txt.footnote, maxLines: 1, overflow: TextOverflow.ellipsis)),
                                FilledButton(
                                    style: FilledButton.styleFrom(
                                        minimumSize: const Size(0, 44),
                                        padding: const EdgeInsets.symmetric(horizontal: 14),
                                        textStyle: Txt.subhead.copyWith(fontSize: 14, fontWeight: FontWeight.w600)),
                                    onPressed: () => context.push('/place/${p.id}'),
                                    child: Text(isEn ? 'View Details →' : 'شوف التفاصيل ←'))
                              ]),
                            ]))
                      ]))),
                ),
              ),
            ),
          for (final e in msg.events)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340), child: EventCard(event: e)),
            ),
          if (first != null && first.acceptsBookings)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton(
                onPressed: () async {
                  final ok = await showBookingSheet(context, first);
                  if (ok == true && context.mounted) toast(context, tr('انرسل طلب الحجز'));
                },
                child: Text(trf('احجز بـ{0}', [(first.name)])),
              ),
            ),
          if (msg.places.isNotEmpty)
            Padding(
                padding: const EdgeInsetsDirectional.only(top: 10, start: 44),
                child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
                  _Thumb(
                      icon: msg.liked == true ? Icons.thumb_up : Icons.thumb_up_outlined,
                      label: isEn ? 'I like it, save it' : 'عجبني، احفظه',
                      onTap: onLike),
                  _Thumb(
                      icon: msg.liked == false ? Icons.thumb_down : Icons.thumb_down_outlined,
                      label: isEn ? 'Show me something else' : 'شوفلي شي ثاني',
                      onTap: onAnother),
                ])),
        ],
      ),
    );
  }
}

/// 👍 saves the first place, 👎 asks the same question again without these places.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
      message: label,
      child: Tappable(
          label: label,
          onTap: onTap,
          child: Container(
              width: 54,
              height: 44,
              decoration: glassBox(radius: 22, lifted: false),
              child: Icon(icon, size: 20, color: AppColors.label))));
}
