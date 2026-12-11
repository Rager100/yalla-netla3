import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

// The pages behind حسابي. Each one is pushed inside the account tab:
// the tab bar stays, the back button reads «حسابي», swipe from the edge goes back.

const _back = 'حسابي';

/// A personal page opened by a guest (or right after signing out on it).
class _NeedsAccount extends StatelessWidget {
  const _NeedsAccount();

  @override
  Widget build(BuildContext context) =>
      const SignInPrompt(title: 'سجّل دخول', message: 'هالصفحة إلك إنت، فتحتاج حساب حتى تشوفها.');
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.all(32), child: CupertinoActivityIndicator());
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
  toast(context, 'نسخنا كودك، دزّه لربعك');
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
      title: 'الملف الشخصي',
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
            footer: const Text('اسمك يبين ويا تقييماتك وبترتيب الربع.'),
            children: [
              CupertinoListTile(
                title: const Text('الاسم'),
                additionalInfo: Text(p.displayName),
                trailing: const CupertinoListTileChevron(),
                onTap: () => _editName(context, p.displayName),
              ),
              if (code != null)
                CupertinoListTile(
                  title: const Text('كود الصداقة'),
                  additionalInfo: Text(code, textDirection: TextDirection.ltr),
                  trailing: Icon(CupertinoIcons.doc_on_doc, size: 18, color: AppColors.secondary),
                  onTap: () => _copyCode(context, code),
                ),
              CupertinoListTile(
                title: const Text('المستوى'),
                additionalInfo: Text(levelFor(p.points).title),
                trailing: const CupertinoListTileChevron(),
                onTap: () => context.push('/account/levels'),
              ),
              CupertinoListTile(
                title: const Text('عضو من'),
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
      title: 'الاسم',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(controller: ctrl, maxLength: 40, autofocus: true, decoration: const InputDecoration(hintText: 'اسمك')),
          const SizedBox(height: 8),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('احفظ')),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || name.isEmpty || name == current || !context.mounted) return;
    try {
      await repoOf(context).updateProfile(displayName: name);
      if (context.mounted) await context.read<AppState>().refreshProfile();
      if (context.mounted) toast(context, 'تغيّر اسمك');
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
      title: 'محفظة النقاط',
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
          Container(
            margin: const EdgeInsets.symmetric(horizontal: Gap.pad),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: AppColors.accentTint, borderRadius: BorderRadius.circular(16)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('رصيدك', style: Txt.footnote),
                Text(
                  '${formatCount(points)} نقطة',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: AppColors.accentInk),
                ),
                if (next != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: (points / next.min).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: AppColors.surface,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('باقيلك ${formatCount(next.min - points)} نقطة حتى توصل لمستوى «${next.title}».', style: Txt.secondary),
                ],
              ],
            ),
          ),
          _section(
            header: const Text('شلون تجمع نقاط'),
            children: [
              for (final (what, n) in [
                ('تقييم مكان', Points.review),
                ('صورة ويا التقييم', Points.photo),
                ('فيديو ويا التقييم', Points.video),
                ('زيارة بكود عرض', Points.visit),
              ])
                CupertinoListTile(
                  title: Text(what),
                  trailing: Text(
                    plusPoints(n),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.accentInk),
                  ),
                ),
            ],
          ),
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
                header: const Text('آخر الحركات'),
                children: [
                  if (list.isEmpty)
                    const EmptyNote('ماكو حركات بعد. اكتب أول تقييم وخذ 20 نقطة!', icon: CupertinoIcons.star)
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
      note = 'اجمع نقاط من التقييمات والزيارات، وكل ما تطلع مستوى تفتح مزايا جديدة.';
    } else if (next == null) {
      note = 'وصلت لأعلى مستوى. شكراً إلك!';
    } else {
      note = 'عندك ${formatCount(points)} نقطة. باقيلك ${formatCount(next.min - points)} لمستوى «${next.title}».';
    }
    return InlinePage(
      title: 'المستويات والمزايا',
      previousTitle: _back,
      children: [
        _section(
          footer: Text(note),
          children: [
            for (final l in levels)
              _Row(
                leading: Icon(
                  app.signedIn && l.min <= points ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.circle,
                  size: 24,
                  color: app.signedIn && l.min <= points ? AppColors.accentInk : AppColors.chevron,
                ),
                title: Row(
                  children: [
                    Flexible(child: Text(l.title, style: const TextStyle(fontWeight: FontWeight.w600))),
                    if (app.signedIn && l == current) ...[
                      const SizedBox(width: 8),
                      const _Pill('مستواك'),
                    ],
                  ],
                ),
                subtitle: Text(l.perk),
                trailing: Text(l.min == 0 ? 'البداية' : '${formatCount(l.min)} نقطة', style: Txt.footnote),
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
    if (!await confirmDestructive(context, title: 'تلغي حجزك بـ${b.placeName ?? 'المكان'}؟', action: 'إلغاء الحجز')) return;
    if (!mounted) return;
    try {
      await repoOf(context).setBookingStatus(b.id, BookingStatus.cancelled);
      if (!mounted) return;
      toast(context, 'انلغى الحجز');
      _reload();
    } catch (e) {
      if (mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return InlinePage(
      title: 'حجوزاتي',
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
                  const EmptyNote('ماكو حجوزات بعد. احجز طاولة من صفحة أي مكان، ببلاش.', icon: CupertinoIcons.ticket),
                  _Row(
                    title: Text('دوّر على مكان', style: TextStyle(color: AppColors.accentInk, fontWeight: FontWeight.w600)),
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
                      header: const Text('الجاية'),
                      children: [for (final b in upcoming) _bookingRow(b, cancellable: true)],
                    ),
                  if (past.isNotEmpty)
                    _section(
                      header: const Text('السابقة والملغية'),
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
        title: Text(b.placeName ?? 'مكان', style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${formatDate(b.date)} · ${formatTime12(b.time)} · ${b.people} أشخاص'),
            const SizedBox(height: 6),
            StatusPill(status: b.status),
          ],
        ),
        trailing: cancellable ? _RowAction(text: 'إلغاء', danger: true, onTap: () => _cancel(b)) : null,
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
      title: 'تقييماتي',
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
                  const EmptyNote('بعدك ما قيّمت أي مكان. كل تقييم ينطيك ${Points.review} نقطة.', icon: CupertinoIcons.star),
                  _Row(
                    title: Text('اكتب أول تقييم', style: TextStyle(color: AppColors.accentInk, fontWeight: FontWeight.w600)),
                    onTap: () => context.go('/review'),
                  ),
                ]);
              }
              return _section(
                header: Text('${formatCount(list.length)} تقييم'),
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
                              child: Text(place?.name ?? 'مكان', style: const TextStyle(fontWeight: FontWeight.w600)),
                            ),
                            if (r.verified) ...[const SizedBox(width: 6), const VerifiedBadge()],
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Semantics(
                              label: '${r.rating} من 5',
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
                        trailing: place == null
                            ? null
                            : Icon(CupertinoIcons.chevron_forward, size: 17, color: AppColors.chevron),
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
    toast(context, 'صرتوا ربع');
    _reload();
  }

  Future<void> _unfollow(Friend f) async {
    if (!await confirmDestructive(context, title: 'تلغي متابعة ${f.name}؟', action: 'إلغاء المتابعة')) return;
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
      title: 'ربعي',
      previousTitle: _back,
      trailing: app.signedIn
          ? Tappable(
              label: 'ضيف صديق',
              onTap: _add,
              child: const SizedBox(width: 44, height: 44, child: Icon(CupertinoIcons.person_add, size: 24)),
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
              header: const Text('كود صداقتك'),
              footer: const Text('دزّه لربعك حتى يضيفوك ويشوفون تقييماتك.'),
              children: [
                _Row(
                  label: 'انسخ كودك $code',
                  onTap: () => _copyCode(context, code),
                  title: Text(
                    code,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 4),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('انسخ', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.accentInk)),
                      const SizedBox(width: 6),
                      Icon(CupertinoIcons.doc_on_doc, size: 18, color: AppColors.accentInk),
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
                header: Text(list.isEmpty ? 'تتابعهم' : 'تتابعهم (${formatCount(list.length)})'),
                children: [
                  if (list.isEmpty) const EmptyNote('ما تتابع أحد بعد.', icon: CupertinoIcons.person_2),
                  for (final f in list)
                    _Row(
                      leading: Avatar(name: f.name, size: 40),
                      title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${formatCount(f.points)} نقطة · ${levelFor(f.points).title}'),
                      trailing: _RowAction(text: 'إلغاء المتابعة', onTap: () => _unfollow(f)),
                    ),
                  _Row(
                    leading: Icon(CupertinoIcons.person_add, size: 22, color: AppColors.accentInk),
                    title: Text('ضيف صديق بكوده', style: TextStyle(color: AppColors.accentInk, fontWeight: FontWeight.w600)),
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
    if (!await confirmDestructive(context, title: 'تطلع من حسابك؟', action: 'تسجيل خروج')) return;
    if (!context.mounted) return;
    final repo = repoOf(context);
    final router = GoRouter.of(context);
    await repo.signOut();
    router.go('/account');
    if (context.mounted) toast(context, 'طلعت من حسابك');
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmDestructive(
      context,
      title: 'تحذف حسابك نهائياً؟',
      message: 'راح تنمسح نقاطك وتقييماتك وحجوزاتك وطلعاتك، وما تگدر ترجعها.',
      action: 'احذف حسابي',
    );
    if (!ok || !context.mounted) return;
    final repo = repoOf(context);
    final router = GoRouter.of(context);
    try {
      await repo.deleteAccount();
      router.go('/account');
      if (context.mounted) toast(context, 'انحذف حسابك');
    } catch (e) {
      if (context.mounted) toastError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.profile;
    return InlinePage(
      title: 'الإعدادات',
      previousTitle: _back,
      children: [
        if (app.signedIn)
          _section(
            header: const Text('التنبيهات'),
            footer: const Text('تأكيد الحجوزات، وتذكير قبل الطلعة وبعدها.'),
            children: [
              CupertinoListTile(
                leading: const TileIcon(CupertinoIcons.bell_fill, Color(0xFFFF3B30)),
                title: const Text('الإشعارات'),
                trailing: CupertinoSwitch(
                  value: profile?.notifications ?? false,
                  activeTrackColor: AppColors.accent,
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
          header: const Text('المظهر'),
          footer: const Text('«تلقائي» يمشي ويا وضع تلفونك.'),
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: ValueListenableBuilder<Appearance>(
                  valueListenable: appearance,
                  builder: (_, current, __) => CupertinoSlidingSegmentedControl<Appearance>(
                    groupValue: current,
                    onValueChanged: (v) {
                      if (v == null) return;
                      HapticFeedback.selectionClick();
                      appearance.value = v;
                    },
                    children: {
                      for (final a in Appearance.values)
                        a: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(a.label, style: const TextStyle(fontSize: 15)),
                        ),
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        if (app.signedIn)
          _section(
            header: const Text('الحساب'),
            footer: const Text('حذف الحساب يمسح كل بياناتك نهائياً.'),
            children: [
              CupertinoListTile(
                title: Text('تسجيل خروج', style: TextStyle(color: AppColors.danger)),
                onTap: () => _signOut(context),
              ),
              CupertinoListTile(
                title: Text('حذف الحساب', style: TextStyle(color: AppColors.danger)),
                onTap: () => _delete(context),
              ),
            ],
          ),
      ],
    );
  }
}
