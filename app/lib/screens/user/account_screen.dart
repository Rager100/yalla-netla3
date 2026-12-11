import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:yalla_netla3/config.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

/// iOS Settings-style account tab.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.profile;
    final points = profile?.points ?? 0;

    return LargeTitlePage(
      title: 'حسابي',
      background: AppColors.grouped,
      onRefresh: app.signedIn ? app.refreshProfile : null,
      children: [
        const SizedBox(height: 8),
        if (!app.signedIn)
          const SignInPrompt(title: 'هلا بيك', message: 'سجّل دخول حتى تجمع نقاط، تحجز طاولات وتحفظ طلعاتك.')
        else
          _ProfileCard(profile: profile),
        const SizedBox(height: 8),
        if (app.memberships.isNotEmpty)
          CupertinoListSection.insetGrouped(
            backgroundColor: AppColors.grouped,
            children: [
              CupertinoListTile(
                leading: const TileIcon(CupertinoIcons.building_2_fill, Color(0xFFFF9500)),
                title: const Text('لوحة المطعم'),
                subtitle: Text(app.memberships.map((m) => m.placeName).join('، ')),
                trailing: const CupertinoListTileChevron(),
                onTap: () => context.push('/owner'),
              ),
            ],
          ),
        CupertinoListSection.insetGrouped(
          backgroundColor: AppColors.grouped,
          header: const Text('مكافآت يلا نطلع'),
          children: [
            CupertinoListTile(
              leading: TileIcon(CupertinoIcons.star_circle_fill, AppColors.accentInk),
              title: const Text('محفظة النقاط'),
              additionalInfo: app.signedIn ? Text('${formatCount(points)} نقطة') : null,
              trailing: const CupertinoListTileChevron(),
              onTap: () => _wallet(context),
            ),
            CupertinoListTile(
              leading: const TileIcon(CupertinoIcons.gift_fill, Color(0xFFAF52DE)),
              title: const Text('مزايا الأعضاء'),
              additionalInfo: Text(levelFor(points).title),
              trailing: const CupertinoListTileChevron(),
              onTap: () => _perks(context),
            ),
            CupertinoListTile(
              leading: const TileIcon(CupertinoIcons.ticket_fill, Color(0xFF0A84FF)),
              title: const Text('حجوزاتي'),
              trailing: const CupertinoListTileChevron(),
              onTap: () => _bookings(context),
            ),
          ],
        ),
        if (app.signedIn)
          CupertinoListSection.insetGrouped(
            backgroundColor: AppColors.grouped,
            header: const Text('الربع'),
            children: [
              CupertinoListTile(
                leading: const TileIcon(CupertinoIcons.person_2_fill, Color(0xFF0A84FF)),
                title: const Text('ربعي'),
                additionalInfo: profile?.friendCode == null ? null : Text('كودك ${profile!.friendCode}'),
                trailing: const CupertinoListTileChevron(),
                onTap: () => showFriendsSheet(context),
              ),
              CupertinoListTile(
                leading: const TileIcon(CupertinoIcons.person_add, Color(0xFF34C759)),
                title: const Text('ضيف صديق بكوده'),
                trailing: const CupertinoListTileChevron(),
                onTap: () => showAddFriendSheet(context),
              ),
            ],
          ),
        CupertinoListSection.insetGrouped(
          backgroundColor: AppColors.grouped,
          header: const Text('الإعدادات'),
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
            CupertinoListTile(
              leading: const TileIcon(CupertinoIcons.circle_lefthalf_fill, Color(0xFF5856D6)),
              title: const Text('المظهر'),
              trailing: ValueListenableBuilder<Appearance>(
                valueListenable: appearance,
                builder: (_, current, __) => CupertinoSlidingSegmentedControl<Appearance>(
                  groupValue: current,
                  onValueChanged: (v) {
                    if (v != null) appearance.value = v;
                  },
                  children: {
                    for (final a in Appearance.values)
                      a: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(a.label, style: const TextStyle(fontSize: 13)),
                      ),
                  },
                ),
              ),
            ),
            CupertinoListTile(
              leading: const TileIcon(CupertinoIcons.question_circle_fill, Color(0xFF8E8E93)),
              title: const Text('الدعم والمساعدة'),
              trailing: const CupertinoListTileChevron(),
              onTap: () => launchUrl(
                Uri.parse('mailto:${AppConfig.supportEmail}?subject=${Uri.encodeComponent('دعم يلا نطلع')}'),
              ),
            ),
          ],
        ),
        if (app.signedIn)
          CupertinoListSection.insetGrouped(
            backgroundColor: AppColors.grouped,
            hasLeading: false,
            children: [
              CupertinoListTile(
                title: Text('تسجيل خروج', style: TextStyle(color: AppColors.danger)),
                onTap: () async {
                  if (!await confirmDestructive(context, title: 'تطلع من حسابك؟', action: 'تسجيل خروج')) return;
                  if (!context.mounted) return;
                  await repoOf(context).signOut();
                  if (context.mounted) toast(context, 'طلعت من حسابك');
                },
              ),
            ],
          ),
        const SizedBox(height: 8),
        Center(child: Text('يلا نطلع · بغداد', style: Txt.caption)),
      ],
    );
  }

  Future<void> _wallet(BuildContext context) async {
    if (!await requireSignIn(context) || !context.mounted) return;
    final points = context.read<AppState>().profile?.points ?? 0;
    final next = nextLevel(points);
    final history = repoOf(context).pointsHistory();
    await showAppSheet<void>(
      context,
      title: 'محفظة النقاط',
      builder: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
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
                  Text('باقيلك ${next.min - points} نقطة حتى توصل لمستوى «${next.title}».', style: Txt.secondary),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text('آخر الحركات', style: Txt.headline),
          const SizedBox(height: 4),
          FutureBuilder<List<PointsEntry>>(
            future: history,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Padding(padding: EdgeInsets.all(20), child: CupertinoActivityIndicator());
              }
              final list = snap.data ?? const <PointsEntry>[];
              if (list.isEmpty) return const EmptyNote('ماكو حركات بعد. اكتب أول تقييم وخذ 20 نقطة!');
              return Column(
                children: [
                  for (final e in list)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: AppColors.separator, width: 0.5)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.reason == 'review' ? 'تقييم' : e.reason, style: Txt.callout),
                                Text(relativeDay(e.createdAt, DateTime.now()), style: Txt.footnote),
                              ],
                            ),
                          ),
                          Text(
                            plusPoints(e.amount),
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.accentInk),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _perks(BuildContext context) {
    final points = context.read<AppState>().profile?.points ?? 0;
    final current = levelFor(points);
    return showAppSheet<void>(
      context,
      title: 'مزايا الأعضاء',
      builder: (_) => Column(
        children: [
          for (final l in levels)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: l == current ? AppColors.accentTint : AppColors.bg,
                border: Border.all(color: l == current ? AppColors.accentInk : AppColors.separator),
                borderRadius: BorderRadius.circular(Gap.radius),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(l.title, style: Txt.headline),
                            if (l == current) ...[
                              const SizedBox(width: 8),
                              Text(
                                'مستواك',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accentInk),
                              ),
                            ],
                          ],
                        ),
                        Text(l.perk, style: Txt.secondary),
                      ],
                    ),
                  ),
                  Text('${formatCount(l.min)}+', style: Txt.footnote),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _bookings(BuildContext context) async {
    if (!await requireSignIn(context) || !context.mounted) return;
    await showAppSheet<void>(context, title: 'حجوزاتي', builder: (_) => const _MyBookings());
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile});
  final Profile? profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final points = p?.points ?? 0;
    final level = levelFor(points);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
      child: Tappable(
        label: 'تعديل الاسم',
        onTap: p == null ? null : () => _editName(context, p.displayName),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(16)),
          child: Row(
            children: [
              Avatar(name: p?.displayName ?? '', size: 60),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p?.displayName ?? '…', style: Txt.title3, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(
                      p == null ? '' : '${level.title} · ${formatCount(points)} نقطة · من ${p.createdAt.year}',
                      style: Txt.footnote,
                    ),
                  ],
                ),
              ),
              Icon(CupertinoIcons.right_chevron, size: 17, color: AppColors.chevron),
            ],
          ),
        ),
      ),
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
    } catch (e) {
      if (context.mounted) toastError(context, e);
    }
  }
}

class _MyBookings extends StatefulWidget {
  const _MyBookings();

  @override
  State<_MyBookings> createState() => _MyBookingsState();
}

class _MyBookingsState extends State<_MyBookings> {
  late Future<List<Booking>> _future;

  @override
  void initState() {
    super.initState();
    _future = repoOf(context).myBookings();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Booking>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(padding: EdgeInsets.all(20), child: CupertinoActivityIndicator());
        }
        if (snap.hasError) {
          return ErrorRetry(
            message: friendlyError(snap.error!),
            onRetry: () => setState(() => _future = repoOf(context).myBookings()),
          );
        }
        final list = snap.data!;
        if (list.isEmpty) return const EmptyNote('ماكو حجوزات بعد. احجز طاولة من صفحة أي مكان.', icon: CupertinoIcons.ticket);
        final today = dateOnly(DateTime.now());
        return Column(
          children: [
            for (final b in list)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.separator),
                  borderRadius: BorderRadius.circular(Gap.radius),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.placeName ?? '', style: Txt.headline),
                          Text('${formatDate(b.date)} · ${formatTime12(b.time)} · ${b.people} أشخاص', style: Txt.footnote),
                          const SizedBox(height: 6),
                          StatusPill(status: b.status),
                        ],
                      ),
                    ),
                    if (b.status != BookingStatus.cancelled && !b.date.isBefore(today))
                      Tappable(
                        label: 'إلغاء الحجز',
                        onTap: () async {
                          if (!await confirmDestructive(context, title: 'تلغي الحجز؟', action: 'إلغاء الحجز')) return;
                          if (!context.mounted) return;
                          try {
                            await repoOf(context).setBookingStatus(b.id, BookingStatus.cancelled);
                            setState(() => _future = repoOf(context).myBookings());
                          } catch (e) {
                            if (context.mounted) toastError(context, e);
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Text('إلغاء', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.danger)),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
