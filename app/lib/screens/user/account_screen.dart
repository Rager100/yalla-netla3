import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:yalla_netla3/config.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.profile;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.pad, 40, Gap.pad, 120),
        children: [
          const Text('حسابي', style: Txt.xl),
          const SizedBox(height: 18),
          if (!app.signedIn)
            const SignInPrompt(message: 'سجّل دخول حتى تجمع نقاط، تحجز طاولات وتحفظ طلعاتك.')
          else
            _ProfileCard(profile: profile),
          const SizedBox(height: 18),
          if (app.memberships.isNotEmpty) ...[
            Material(
              color: AppColors.accentDeep,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppColors.accent),
              ),
              child: ListTile(
                leading: const Icon(Icons.storefront_outlined, color: AppColors.accent),
                title: const Text('لوحة المطعم', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(app.memberships.map((m) => m.placeName).join('، ')),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => context.push('/owner'),
              ),
            ),
            const SizedBox(height: 18),
          ],
          const _Section('مكافآت يلا نطلع'),
          _Row(icon: Icons.layers_outlined, label: 'محفظة النقاط', onTap: () => _wallet(context)),
          _Row(icon: Icons.emoji_events_outlined, label: 'مزايا الأعضاء', onTap: () => _perks(context)),
          _Row(icon: Icons.confirmation_number_outlined, label: 'حجوزاتي', onTap: () => _bookings(context)),
          const SizedBox(height: 18),
          const _Section('التواصل'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            secondary: const Icon(Icons.notifications_none),
            title: const Text('الإشعارات', style: TextStyle(fontWeight: FontWeight.w600)),
            value: profile?.notifications ?? true,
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
          const Divider(height: 1),
          const SizedBox(height: 18),
          const _Section('إدارة الحساب'),
          _Row(
            icon: Icons.help_outline,
            label: 'الدعم',
            onTap: () => launchUrl(Uri.parse('mailto:${AppConfig.supportEmail}?subject=${Uri.encodeComponent('دعم يلا نطلع')}')),
          ),
          if (app.signedIn)
            _Row(
              icon: Icons.logout,
              label: 'تسجيل خروج',
              last: true,
              onTap: () async {
                await repoOf(context).signOut();
                if (context.mounted) toast(context, 'طلعت من حسابك');
              },
            ),
        ],
      ),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text('$points', style: Txt.xl.copyWith(color: AppColors.accent)),
              const SizedBox(width: 8),
              const Text('نقطة', style: Txt.small),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 6),
            Text('باقيلك ${next.min - points} نقطة حتى توصل لمستوى «${next.title}».', style: Txt.smallSoft),
          ],
          const SizedBox(height: 16),
          const Text('آخر الحركات', style: Txt.strong),
          const SizedBox(height: 8),
          FutureBuilder<List<PointsEntry>>(
            future: history,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final list = snap.data ?? const <PointsEntry>[];
              if (list.isEmpty) return const EmptyNote('ماكو حركات بعد. اكتب أول تقييم وخذ 20 نقطة!');
              return Column(
                children: [
                  for (final e in list)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(e.reason == 'review' ? 'تقييم' : e.reason),
                      subtitle: Text(relativeDay(e.createdAt, DateTime.now())),
                      trailing: Text('+${e.amount}', style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700)),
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
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: l == current ? AppColors.accentDeep : AppColors.surface2,
                border: Border.all(color: l == current ? AppColors.accent : AppColors.border),
                borderRadius: BorderRadius.circular(Gap.radius),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.title, style: Txt.strong),
                        Text(l.perk, style: Txt.smallSoft),
                      ],
                    ),
                  ),
                  Text('${l.min}+ نقطة', style: Txt.xs),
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
    final level = levelFor(p?.points ?? 0);
    return Material(
      color: AppColors.surface3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.border)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: p == null ? null : () => _editName(context, p.displayName),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Avatar(name: p?.displayName ?? '', size: 64, filled: true),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p?.displayName ?? '...', style: Txt.h3),
                    Text(
                      p == null ? '' : 'انضم ${p.createdAt.year} · ${p.points} نقطة · ${level.title}',
                      style: Txt.smallSoft,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.edit_outlined, size: 18, color: AppColors.textMuted),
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
      title: 'الملف الشخصي',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(controller: ctrl, maxLength: 40, autofocus: true, decoration: const InputDecoration(labelText: 'الاسم')),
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
        if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) {
          return ErrorRetry(message: friendlyError(snap.error!), onRetry: () => setState(() => _future = repoOf(context).myBookings()));
        }
        final list = snap.data!;
        if (list.isEmpty) return const EmptyNote('ماكو حجوزات بعد. احجز طاولة من صفحة أي مطعم.');
        final today = dateOnly(DateTime.now());
        return Column(
          children: [
            for (final b in list)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface2,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(Gap.radius),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.placeName ?? '', style: Txt.strong),
                          Text('${formatDate(b.date)} · ${b.time} · ${b.people} أشخاص', style: Txt.smallSoft),
                          Text(b.status.label, style: TextStyle(fontSize: 12, color: _statusColor(b.status))),
                        ],
                      ),
                    ),
                    if (b.status != BookingStatus.cancelled && !b.date.isBefore(today))
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                        onPressed: () async {
                          try {
                            await repoOf(context).setBookingStatus(b.id, BookingStatus.cancelled);
                            setState(() => _future = repoOf(context).myBookings());
                          } catch (e) {
                            if (context.mounted) toastError(context, e);
                          }
                        },
                        child: const Text('إلغاء'),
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

Color _statusColor(BookingStatus s) => switch (s) {
      BookingStatus.pending => AppColors.gold,
      BookingStatus.confirmed => AppColors.accent,
      BookingStatus.cancelled => AppColors.textMuted,
    };

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(text, style: Txt.h3));
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.onTap, this.last = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon),
          title: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_left, size: 20),
          onTap: onTap,
        ),
        if (!last) const Divider(height: 1),
      ],
    );
  }
}
