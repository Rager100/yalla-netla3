import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:yalla_netla3/widgets/outly.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

// The pages behind حسابي. Each one is pushed inside the account tab:
// the tab bar stays, the back button reads «حسابي», swipe from the edge goes back.

String get _back => tr('حسابي');

/// A personal page opened by a guest (or right after signing out on it).
class _NeedsAccount extends StatelessWidget {
  const _NeedsAccount();

  @override
  Widget build(BuildContext context) =>
      SignInPrompt(title: tr('سجّل دخول'), message: tr('هالصفحة إلك إنت، فتحتاج حساب حتى تشوفها.'));
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.all(32), child: CupertinoActivityIndicator());
}

/// A list row whose text may wrap (CupertinoListTile keeps titles to one line).
class _Row extends StatelessWidget {
  const _Row({required this.title, this.subtitle, this.leading, this.trailing, this.onTap, this.label});

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final lead = leading;
    final sub = subtitle;
    final trail = trailing;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            if (lead != null) ...[lead, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  DefaultTextStyle.merge(style: Txt.body.copyWith(color: AppColors.label), child: title),
                  if (sub != null) ...[const SizedBox(height: 2), DefaultTextStyle.merge(style: Txt.footnote, child: sub)],
                ],
              ),
            ),
            if (trail != null) ...[const SizedBox(width: 10), trail],
          ],
        ),
      ),
    );
    final tap = onTap;
    return tap == null ? row : Tappable(label: label, onTap: tap, child: row);
  }
}

/// A plain text button for a row (إلغاء، إلغاء المتابعة): 44pt tall.
class _RowAction extends StatelessWidget {
  const _RowAction({required this.text, required this.onTap, this.danger = false});
  final String text;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) => Tappable(
        label: text,
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: danger ? AppColors.danger : AppColors.accentInk,
              ),
            ),
          ),
        ),
      );
}

Widget _section({Widget? header, Widget? footer, required List<Widget> children}) => CupertinoListSection.insetGrouped(
      backgroundColor: AppColors.grouped,
      header: header,
      footer: footer,
      children: children,
    );

void _copyCode(BuildContext context, String code) {
  Clipboard.setData(ClipboardData(text: code));
  HapticFeedback.selectionClick();
  toast(context, tr('نسخنا كودك، دزّه لربعك'));
}

// ─────────────────────────────────────────────────────────────── profile

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.profile;
    final code = p?.friendCode;
    return InlinePage(
      title: tr('الملف الشخصي'),
      previousTitle: _back,
      onRefresh: app.signedIn ? app.refreshProfile : null,
      children: [
        if (!app.signedIn)
          const _NeedsAccount()
        else if (p == null)
          const _Loading()
        else ...[
          const SizedBox(height: 8),
          Center(child: Avatar(name: p.displayName, size: 88)),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
            child: Text(p.displayName, style: Txt.title2, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 6),
          Center(child: _Pill(levelFor(p.points).title)),
          const SizedBox(height: 8),
          _section(
            footer: Text(tr('اسمك يبين ويا تقييماتك وبترتيب الربع.')),
            children: [
              CupertinoListTile(
                title: Text(tr('الاسم')),
                additionalInfo: Text(p.displayName),
                trailing: const CupertinoListTileChevron(),
                onTap: () => _editName(context, p.displayName),
              ),
              if (code != null)
                CupertinoListTile(
                  title: Text(tr('كود الصداقة')),
                  additionalInfo: Text(code, textDirection: TextDirection.ltr),
                  trailing: Icon(AppIcons.doc_on_doc, size: 18, color: AppColors.secondary),
                  onTap: () => _copyCode(context, code),
                ),
              CupertinoListTile(
                title: Text(tr('المستوى')),
                additionalInfo: Text(levelFor(p.points).title),
                trailing: const CupertinoListTileChevron(),
                onTap: () => context.push('/account/levels'),
              ),
              CupertinoListTile(
                title: Text(tr('عضو من')),
                additionalInfo: Text(formatMonthYear(p.createdAt)),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _editName(BuildContext context, String current) async {
    final ctrl = TextEditingController(text: current);
    final name = await showAppSheet<String>(
      context,
      title: tr('الاسم'),
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(controller: ctrl, maxLength: 40, autofocus: true, decoration: InputDecoration(hintText: tr('اسمك'))),
          const SizedBox(height: 8),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: Text(tr('احفظ'))),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty || name == current || !context.mounted) return;
    try {
      await repoOf(context).updateProfile(displayName: name);
      if (context.mounted) await context.read<AppState>().refreshProfile();
      if (context.mounted) toast(context, tr('تغيّر اسمك'));
    } catch (e) {
      if (context.mounted) toastError(context, e);
    }
  }
}

/// Small green label: the member level, «مستواك».
class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: AppColors.accentTint, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.accentInk)),
      );
}

// ─────────────────────────────────────────────────────────────── points

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  Future<List<PointsEntry>>? _history;
  bool? _wasSignedIn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = context.watch<AppState>().signedIn;
    if (_wasSignedIn != signedIn) {
      _wasSignedIn = signedIn;
      _history = signedIn ? repoOf(context).pointsHistory() : null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final points = app.profile?.points ?? 0;
    final next = nextLevel(points);
    final now = DateTime.now();
    return InlinePage(
      title: tr('محفظة النقاط'),
      previousTitle: _back,
      onRefresh: app.signedIn
          ? () async {
              final f = repoOf(context).pointsHistory();
              setState(() => _history = f);
              await Future.wait([app.refreshProfile(), f]);
            }
          : null,
      children: [
        if (!app.signedIn)
          const _NeedsAccount()
        else ...[
          Material(
              color: AppColors.bg,
              child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const OutlyHeader(),
                    OutlyTitle(isEn ? 'Rewards & Membership' : 'المكافآت والعضوية',
                        isEn ? 'Earn points and unlock benefits with Outly.' : 'اجمع نقاط وافتح مزايا جديدة ويا Outly.'),
                    Row(children: [
                      Expanded(
                          child: Container(
                              decoration: panel(color: AppColors.accent),
                              padding: const EdgeInsets.all(14),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(isEn ? 'YOUR POINTS' : 'نقاطك', style: Txt.caption.copyWith(color: Colors.white)),
                                Text(formatCount(points), style: Txt.largeTitle.copyWith(color: Colors.white)),
                                const Icon(Icons.toll_outlined, color: lime, size: 20)
                              ]))),
                      const SizedBox(width: 10),
                      Expanded(
                          child: InkWell(
                              onTap: () => context.push('/account/levels'),
                              child: Container(
                                  decoration: panel(),
                                  padding: const EdgeInsets.all(14),
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(isEn ? 'MEMBERSHIP' : 'عضويتك', style: Txt.caption),
                                    FittedBox(child: Text(levelFor(points).title, style: Txt.title1)),
                                    const Icon(Icons.workspace_premium_outlined, size: 26)
                                  ]))))
                    ]),
                    if (next != null)
                      Container(
                          margin: const EdgeInsets.symmetric(vertical: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: panel(),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(isEn ? 'Progress to ${next.title}' : 'تقدّمك نحو ${next.title}', style: Txt.title3),
                            Text(trf('باقيلك {0} نقطة حتى توصل لمستوى «{1}».', [formatCount(next.min - points), next.title]),
                                style: Txt.footnote),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                                value: points / next.min,
                                minHeight: 9,
                                borderRadius: BorderRadius.circular(8),
                                color: AppColors.accent,
                                backgroundColor: AppColors.fillStrong)
                          ])),
                    Text(isEn ? 'How to Earn Points' : tr('شلون تجمع نقاط'), style: Txt.title3),
                    SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                          for (final (what, n, icon) in [
                            (tr('تقييم مكان'), Points.review, Icons.star_outline),
                            (tr('صورة ويا التقييم'), Points.photo, Icons.photo_outlined),
                            (tr('فيديو ويا التقييم'), Points.video, Icons.videocam_outlined),
                            (tr('زيارة بكود عرض'), Points.visit, Icons.qr_code)
                          ])
                            Container(
                                width: 92,
                                margin: const EdgeInsetsDirectional.fromSTEB(0, 8, 6, 12),
                                padding: const EdgeInsets.all(8),
                                decoration: panel(),
                                child: Column(children: [
                                  Icon(icon),
                                  Text(what,
                                      style: Txt.caption,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis),
                                  Container(
                                      decoration: BoxDecoration(
                                          color: AppColors.accentTint, borderRadius: BorderRadius.circular(15)),
                                      padding: const EdgeInsets.symmetric(horizontal: 6),
                                      child: Text(plusPoints(n), style: Txt.caption.copyWith(color: AppColors.label)))
                                ]))
                        ])),
                    if (app.offers.isNotEmpty) ...[
                      Text(isEn ? 'Member Offers' : 'عروض الأعضاء', style: Txt.title3),
                      SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(children: [
                            for (final o in app.offers)
                              if (app.placeById(o.placeId) case final p?)
                                InkWell(
                                    onTap: () => context.push('/place/${o.placeId}'),
                                    child: Container(
                                        width: 130,
                                        height: 140,
                                        margin: const EdgeInsetsDirectional.fromSTEB(0, 8, 8, 12),
                                        clipBehavior: Clip.antiAlias,
                                        decoration: panel(),
                                        child: Stack(fit: StackFit.expand, children: [
                                          PlaceImage(url: p.photos.firstOrNull, fallback: p.color),
                                          Container(
                                              padding: const EdgeInsets.all(9),
                                              decoration: const BoxDecoration(
                                                  gradient: LinearGradient(
                                                      begin: Alignment.topCenter,
                                                      end: Alignment.bottomCenter,
                                                      colors: [Colors.transparent, Colors.black87])),
                                              child: Column(
                                                  mainAxisAlignment: MainAxisAlignment.end,
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(o.title,
                                                        style: Txt.headline.copyWith(color: Colors.white),
                                                        maxLines: 3,
                                                        overflow: TextOverflow.ellipsis),
                                                    Text('${o.minPoints} ${isEn ? "pts" : "نقطة"}',
                                                        style: Txt.caption.copyWith(color: Colors.white))
                                                  ]))
                                        ])))
                          ]))
                    ],
                    Text(isEn ? 'Membership Tiers' : 'مستويات العضوية', style: Txt.title3),
                    SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                          for (final l in levels)
                            InkWell(
                                onTap: () => context.push('/account/levels'),
                                child: Container(
                                    width: 114,
                                    margin: const EdgeInsetsDirectional.fromSTEB(0, 8, 8, 14),
                                    padding: const EdgeInsets.all(10),
                                    decoration: panel().copyWith(
                                        border:
                                            Border.all(color: l.min == levelFor(points).min ? lime : AppColors.separator)),
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Icon(l.min == levelFor(points).min ? Icons.workspace_premium : Icons.star_outline),
                                      Text(l.title, style: Txt.headline),
                                      Text(l.perk, style: Txt.caption)
                                    ])))
                        ]))
                  ]))),
          FutureBuilder<List<PointsEntry>>(
            future: _history,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const _Loading();
              if (snap.hasError) {
                return ErrorRetry(
                  message: friendlyError(snap.error!),
                  onRetry: () => setState(() => _history = repoOf(context).pointsHistory()),
                );
              }
              final list = snap.data ?? const <PointsEntry>[];
              return _section(
                header: Text(tr('آخر الحركات')),
                children: [
                  if (list.isEmpty)
                    EmptyNote(tr('ماكو حركات بعد. اكتب أول تقييم وخذ 20 نقطة!'), icon: AppIcons.star)
                  else
                    for (final e in list)
                      CupertinoListTile(
                        title: Text(pointsReasonLabel(e.reason)),
                        subtitle: Text(relativeDay(e.createdAt, now)),
                        trailing: Text(
                          plusPoints(e.amount),
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.accentInk),
                        ),
                      ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class LevelsScreen extends StatelessWidget {
  const LevelsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final points = app.profile?.points ?? 0;
    final current = levelFor(points);
    final next = nextLevel(points);
    final String note;
    if (!app.signedIn) {
      note = tr('اجمع نقاط من التقييمات والزيارات، وكل ما تطلع مستوى تفتح مزايا جديدة.');
    } else if (next == null) {
      note = tr('وصلت لأعلى مستوى. شكراً إلك!');
    } else {
      note = trf('عندك {0} نقطة. باقيلك {1} لمستوى «{2}».',
          [(formatCount(points)), (formatCount(next.min - points)), (next.title)]);
    }
    return InlinePage(
      title: tr('المستويات والمزايا'),
      previousTitle: _back,
      children: [
        _section(
          footer: Text(note),
          children: [
            for (final l in levels)
              _Row(
                leading: Icon(
                  app.signedIn && l.min <= points ? AppIcons.checkmark_circle_fill : AppIcons.circle,
                  size: 24,
                  color: app.signedIn && l.min <= points ? AppColors.accentInk : AppColors.chevron,
                ),
                title: Row(
                  children: [
                    Flexible(child: Text(l.title, style: const TextStyle(fontWeight: FontWeight.w600))),
                    if (app.signedIn && l == current) ...[
                      const SizedBox(width: 8),
                      _Pill(tr('مستواك')),
                    ],
                  ],
                ),
                subtitle: Text(l.perk),
                trailing: Text(l.min == 0 ? tr('البداية') : trf('{0} نقطة', [(formatCount(l.min))]), style: Txt.footnote),
              ),
          ],
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────── bookings

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  Future<List<Booking>>? _future;
  bool? _wasSignedIn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = context.watch<AppState>().signedIn;
    if (_wasSignedIn != signedIn) {
      _wasSignedIn = signedIn;
      _future = signedIn ? repoOf(context).myBookings() : null;
    }
  }

  void _reload() => setState(() => _future = repoOf(context).myBookings());

  Future<void> _cancel(Booking b) async {
    if (!await confirmDestructive(context,
        title: trf('تلغي حجزك بـ{0}؟', [(b.placeName ?? tr('المكان'))]), action: tr('إلغاء الحجز'))) return;
    if (!mounted) return;
    try {
      await repoOf(context).setBookingStatus(b.id, BookingStatus.cancelled);
      if (!mounted) return;
      toast(context, tr('انلغى الحجز'));
      _reload();
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return InlinePage(
      title: tr('حجوزاتي'),
      previousTitle: _back,
      onRefresh: app.signedIn
          ? () async {
              final f = repoOf(context).myBookings();
              setState(() => _future = f);
              await f;
            }
          : null,
      children: [
        if (!app.signedIn)
          const _NeedsAccount()
        else
          FutureBuilder<List<Booking>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const _Loading();
              if (snap.hasError) return ErrorRetry(message: friendlyError(snap.error!), onRetry: _reload);
              final list = snap.data ?? const <Booking>[];
              if (list.isEmpty) {
                return _section(children: [
                  EmptyNote(tr('ماكو حجوزات بعد. احجز طاولة من صفحة أي مكان، ببلاش.'), icon: AppIcons.ticket),
                  _Row(
                    title:
                        Text(tr('دوّر على مكان'), style: TextStyle(color: AppColors.accentInk, fontWeight: FontWeight.w600)),
                    onTap: () => context.go('/'),
                  ),
                ]);
              }
              final today = dateOnly(DateTime.now());
              bool active(Booking b) => b.status != BookingStatus.cancelled && !b.date.isBefore(today);
              int byTime(Booking a, Booking b) {
                final d = a.date.compareTo(b.date);
                return d != 0 ? d : a.time.compareTo(b.time);
              }

              final upcoming = list.where(active).toList()..sort(byTime);
              final past = list.where((b) => !active(b)).toList()..sort((a, b) => byTime(b, a));
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (upcoming.isNotEmpty)
                    _section(
                      header: Text(tr('الجاية')),
                      children: [for (final b in upcoming) _bookingRow(b, cancellable: true)],
                    ),
                  if (past.isNotEmpty)
                    _section(
                      header: Text(tr('السابقة والملغية')),
                      children: [for (final b in past) _bookingRow(b)],
                    ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _bookingRow(Booking b, {bool cancellable = false}) => _Row(
        label: b.placeName,
        onTap: () => context.push('/place/${b.placeId}'),
        title: Text(b.placeName ?? tr('مكان'), style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(trf('{0} · {1} · {2} أشخاص', [(formatDate(b.date)), (formatTime12(b.time)), (b.people)])),
            const SizedBox(height: 6),
            StatusPill(status: b.status),
          ],
        ),
        trailing: cancellable ? _RowAction(text: tr('إلغاء'), danger: true, onTap: () => _cancel(b)) : null,
      );
}

// ─────────────────────────────────────────────────────────────── reviews

class MyReviewsScreen extends StatefulWidget {
  const MyReviewsScreen({super.key});

  @override
  State<MyReviewsScreen> createState() => _MyReviewsScreenState();
}

class _MyReviewsScreenState extends State<MyReviewsScreen> {
  Future<List<Review>>? _future;
  bool? _wasSignedIn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = context.watch<AppState>().signedIn;
    if (_wasSignedIn != signedIn) {
      _wasSignedIn = signedIn;
      _future = signedIn ? repoOf(context).myReviews() : null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final now = DateTime.now();
    return InlinePage(
      title: tr('تقييماتي'),
      previousTitle: _back,
      onRefresh: app.signedIn
          ? () async {
              final f = repoOf(context).myReviews();
              setState(() => _future = f);
              await f;
            }
          : null,
      children: [
        if (!app.signedIn)
          const _NeedsAccount()
        else
          FutureBuilder<List<Review>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const _Loading();
              if (snap.hasError) {
                return ErrorRetry(
                  message: friendlyError(snap.error!),
                  onRetry: () => setState(() => _future = repoOf(context).myReviews()),
                );
              }
              final list = snap.data ?? const <Review>[];
              if (list.isEmpty) {
                return _section(children: [
                  EmptyNote(trf('بعدك ما قيّمت أي مكان. كل تقييم ينطيك {0} نقطة.', [(Points.review)]), icon: AppIcons.star),
                  _Row(
                    title: Text(tr('اكتب أول تقييم'),
                        style: TextStyle(color: AppColors.accentInk, fontWeight: FontWeight.w600)),
                    onTap: () => context.go('/review'),
                  ),
                ]);
              }
              return _section(
                header: Text(trf('{0} تقييم', [(formatCount(list.length))])),
                children: [
                  for (final r in list)
                    Builder(builder: (context) {
                      final place = app.placeById(r.placeId);
                      return _Row(
                        label: place?.name,
                        onTap: place == null ? null : () => context.push('/place/${place.id}'),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(place?.name ?? tr('مكان'), style: const TextStyle(fontWeight: FontWeight.w600)),
                            ),
                            if (r.verified) ...[const SizedBox(width: 6), const VerifiedBadge()],
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Semantics(
                              label: trf('{0} من 5', [(r.rating)]),
                              excludeSemantics: true,
                              child: Stars(value: r.rating.toDouble(), size: 12),
                            ),
                            if (r.body.trim().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(r.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: Txt.subhead),
                            ],
                            const SizedBox(height: 4),
                            Text(relativeDay(r.createdAt, now)),
                          ],
                        ),
                        trailing: place == null ? null : Icon(AppIcons.chevron_forward, size: 17, color: AppColors.chevron),
                      );
                    }),
                ],
              );
            },
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────── friends

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  Future<List<Friend>>? _future;
  bool? _wasSignedIn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = context.watch<AppState>().signedIn;
    if (_wasSignedIn != signedIn) {
      _wasSignedIn = signedIn;
      _future = signedIn ? repoOf(context).following() : null;
    }
  }

  void _reload() => setState(() => _future = repoOf(context).following());

  Future<void> _add() async {
    final ok = await showAddFriendSheet(context);
    if (ok != true || !mounted) return;
    toast(context, tr('صرتوا ربع'));
    _reload();
  }

  Future<void> _unfollow(Friend f) async {
    if (!await confirmDestructive(context, title: trf('تلغي متابعة {0}؟', [(f.name)]), action: tr('إلغاء المتابعة'))) return;
    if (!mounted) return;
    try {
      await repoOf(context).unfollow(f.id);
      _reload();
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final code = app.profile?.friendCode;
    return InlinePage(
      title: tr('ربعي'),
      previousTitle: _back,
      trailing: app.signedIn
          ? GlassIconButton(
              symbol: 'person.badge.plus',
              fallback: AppIcons.person_add,
              label: tr('ضيف صديق'),
              onPressed: _add,
            )
          : null,
      onRefresh: app.signedIn
          ? () async {
              final f = repoOf(context).following();
              setState(() => _future = f);
              await f;
            }
          : null,
      children: [
        if (!app.signedIn)
          const _NeedsAccount()
        else ...[
          if (code != null)
            _section(
              header: Text(tr('كود صداقتك')),
              footer: Text(tr('دزّه لربعك حتى يضيفوك ويشوفون تقييماتك.')),
              children: [
                _Row(
                  label: trf('انسخ كودك {0}', [code]),
                  onTap: () => _copyCode(context, code),
                  title: Text(
                    code,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 4),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(tr('انسخ'),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.accentInk)),
                      const SizedBox(width: 6),
                      Icon(AppIcons.doc_on_doc, size: 18, color: AppColors.accentInk),
                    ],
                  ),
                ),
              ],
            ),
          FutureBuilder<List<Friend>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) return const _Loading();
              if (snap.hasError) return ErrorRetry(message: friendlyError(snap.error!), onRetry: _reload);
              final list = snap.data ?? const <Friend>[];
              return _section(
                header: Text(list.isEmpty ? tr('تتابعهم') : trf('تتابعهم ({0})', [(formatCount(list.length))])),
                children: [
                  if (list.isEmpty) EmptyNote(tr('ما تتابع أحد بعد.'), icon: AppIcons.person_2),
                  for (final f in list)
                    _Row(
                      leading: Avatar(name: f.name, size: 40),
                      title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(trf('{0} نقطة · {1}', [(formatCount(f.points)), (levelFor(f.points).title)])),
                      trailing: _RowAction(text: tr('إلغاء المتابعة'), onTap: () => _unfollow(f)),
                    ),
                  _Row(
                    leading: Icon(AppIcons.person_add, size: 22, color: AppColors.accentInk),
                    title: Text(tr('ضيف صديق بكوده'),
                        style: TextStyle(color: AppColors.accentInk, fontWeight: FontWeight.w600)),
                    onTap: _add,
                  ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────── settings

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
    if (!await confirmDestructive(context, title: tr('تطلع من حسابك؟'), action: tr('تسجيل خروج'))) return;
    if (!context.mounted) return;
    final repo = repoOf(context);
    final router = GoRouter.of(context);
    await repo.signOut();
    router.go('/account');
    if (context.mounted) toast(context, tr('طلعت من حسابك'));
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmDestructive(
      context,
      title: tr('تحذف حسابك نهائياً؟'),
      message: tr('راح تنمسح نقاطك وتقييماتك وحجوزاتك وطلعاتك، وما تگدر ترجعها.'),
      action: tr('احذف حسابي'),
    );
    if (!ok || !context.mounted) return;
    final repo = repoOf(context);
    final router = GoRouter.of(context);
    try {
      await repo.deleteAccount();
      router.go('/account');
      if (context.mounted) toast(context, tr('انحذف حسابك'));
    } catch (e) {
      if (context.mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.profile;
    return InlinePage(
      title: tr('الإعدادات'),
      previousTitle: _back,
      children: [
        if (app.signedIn)
          _section(
            header: Text(tr('التنبيهات')),
            footer: Text(tr('تأكيد الحجوزات، وتذكير قبل الطلعة وبعدها.')),
            children: [
              CupertinoListTile(
                leading: const TileIcon(AppIcons.bell_fill, Color(0xFFFF3B30)),
                title: Text(tr('الإشعارات')),
                trailing: AppSwitch(
                  value: profile?.notifications ?? false,
                  label: tr('الإشعارات'),
                  onChanged: profile == null
                      ? null
                      : (v) async {
                          try {
                            await repoOf(context).updateProfile(notifications: v);
                            await app.refreshProfile();
                          } catch (e) {
                            if (context.mounted) toastError(context, e);
                          }
                        },
                ),
              ),
            ],
          ),
        _section(
          header: Text(tr('المظهر')),
          footer: Text(tr('«تلقائي» يمشي ويا وضع تلفونك.')),
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: ValueListenableBuilder<Appearance>(
                  valueListenable: appearance,
                  builder: (_, current, __) => AppSegmented(
                    labels: [for (final a in Appearance.values) a.label],
                    index: current.index,
                    label: tr('المظهر'),
                    onChanged: (i) {
                      HapticFeedback.selectionClick();
                      appearance.value = Appearance.values[i];
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        if (app.signedIn)
          _section(
            header: Text(tr('الحساب')),
            footer: Text(tr('حذف الحساب يمسح كل بياناتك نهائياً.')),
            children: [
              CupertinoListTile(
                title: Text(tr('تسجيل خروج'), style: TextStyle(color: AppColors.danger)),
                onTap: () => _signOut(context),
              ),
              CupertinoListTile(
                title: Text(tr('حذف الحساب'), style: TextStyle(color: AppColors.danger)),
                onTap: () => _delete(context),
              ),
            ],
          ),
      ],
    );
  }
}
