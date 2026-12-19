import '../../widgets/glass_surface.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:yalla_netla3/widgets/outly.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';

import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

class _Msg {
  const _Msg.user(this.text)
      : fromUser = true,
        places = const [],
        events = const [];
  const _Msg.bot(this.text, {this.places = const [], this.events = const []}) : fromUser = false;

  final bool fromUser;
  final String text;
  final List<Place> places;
  final List<CityEvent> events;
}

List<String> get _suggestions => [
      tr('اريد كافيه هادي بيه واي فاي ومفتوح هسة'),
      tr('وين أشوف المباراة؟'),
      tr('عشاء عائلي بالكرادة بيه باركينگ'),
      tr('مكان رخيص للربع بيه أرگيلة'),
    ];

/// "اسأل وين نطلع": plain-language search. Uses Claude through the `ask`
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
  bool _thinking = false;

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

  Future<void> _send(String text) async {
    final q = text.trim();
    if (q.isEmpty || _thinking) return;
    _input.clear();
    setState(() {
      _msgs.add(_Msg.user(q));
      _thinking = true;
    });
    _toEnd();

    final app = context.read<AppState>();
    final repo = repoOf(context);
    final now = DateTime.now();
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
        ? await repo.askAssistant(q, [for (final p in app.places) _brief(p, now)])
        : null;
    if (ai != null) {
      final byId = {for (final p in app.places) p.id: p};
      answer =
          _Msg.bot(ai.reply, places: ai.placeIds.map((id) => byId[id]).whereType<Place>().take(4).toList());
    } else if (wantsEvents) {
      final e =
          app.events.where((e) => e.kind == EventKind.match || !q.contains(tr('مباراة'))).take(3).toList();
      answer = e.isEmpty
          ? _Msg.bot(tr('ما عدنا فعاليات مسجلة هالأسبوع. جرّب «كافيه بيه شاشة مباريات».'))
          : _Msg.bot(tr('هذني الجاي:'), events: e);
    } else {
      final parsed = parseAsk(q, app.places.map((p) => p.area).toSet());
      final hits = textMatches(app.places, q);
      if (parsed.isEmpty) {
        // Nothing we parse (a name, a dish, a general "suggest something"): search the text, else suggest.
        answer = hits.isNotEmpty
            ? _Msg.bot(tr('هذني أقرب أماكن لسؤالك:'), places: hits.take(4).toList())
            : _Msg.bot(tr('ما لگيت شي يطابق سؤالك بالضبط، بس هذني من أحسن الأماكن المفتوحة هسة:'),
                places: topPicks(app.places, now));
      } else if (hits.isNotEmpty && parsed.category == null && parsed.area == null) {
        // "وين أكل مندي بيه باركينگ": the dish names the place better than the filters alone.
        final filtered = answerAsk(hits, parsed, now);
        answer = _Msg.bot(tr('هذني أقرب أماكن لسؤالك:'),
            places: (filtered.places.isNotEmpty ? filtered.places : hits.take(4)).toList());
      } else {
        final found = answerAsk(app.places, parsed, now);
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
    setState(() {
      _msgs.add(answer);
      _thinking = false;
    });
    _toEnd();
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
                                child: ActionChip(
                                    avatar: Icon(Icons.auto_awesome_outlined,
                                        size: 16, color: AppColors.accentInk),
                                    shape: const StadiumBorder(),
                                    backgroundColor: AppColors.surface,
                                    label: Text(s),
                                    onPressed: () => _send(s)))
                        ])),
                    const SizedBox(height: 14),
                    for (final m in _msgs) _Bubble(msg: m),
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
  const _Bubble({required this.msg});
  final _Msg msg;

  @override
  Widget build(BuildContext context) {
    final user = msg.fromUser;
    final first = msg.places.isEmpty ? null : msg.places.first;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: user ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: panel(color: user ? AppColors.accent : AppColors.surface),
              child: Text(msg.text,
                  style: TextStyle(fontSize: 16, height: 1.5, color: user ? Colors.white : AppColors.label)),
            ),
          ),
          for (final p in msg.places)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 330),
                child: Container(
                  decoration: panel(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                      onTap: () => context.push('/place/${p.id}'),
                      child: Column(children: [
                        Stack(children: [
                          PlaceImage(
                              url: p.photos.firstOrNull,
                              fallback: p.color,
                              width: double.infinity,
                              height: 130,
                              radius: 14),
                          PositionedDirectional(top: 4, end: 4, child: HeartButton(place: p, glass: true))
                        ]),
                        Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(children: [
                              Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(p.name, style: Txt.title3),
                                FittedBox(child: RatingRow(value: p.rating, count: p.reviewCount))
                              ])),
                              TextButton(
                                  style: TextButton.styleFrom(
                                      backgroundColor: AppColors.accent, foregroundColor: Colors.white),
                                  onPressed: () => context.push('/place/${p.id}'),
                                  child: Text(isEn ? 'View Details →' : 'شوف التفاصيل ←'))
                            ]))
                      ])),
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
        ],
      ),
    );
  }
}
