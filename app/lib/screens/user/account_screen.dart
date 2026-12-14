import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:yalla_netla3/config.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

/// حسابي: who you are at the top, then everything you own, one tap away.
/// Every row opens a page inside this tab (the tab bar stays, swipe back returns).
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _Counts {
  const _Counts({required this.reviews, required this.friends, required this.upcoming});
  final int reviews;
  final int friends;
  final int upcoming;
}

class _AccountScreenState extends State<AccountScreen> {
  Future<_Counts>? _counts;
  bool? _wasSignedIn;

  Future<_Counts> _loadCounts() async {
    final repo = repoOf(context);
    final r = await Future.wait([repo.myReviews(), repo.following(), repo.myBookings()]);
    final today = dateOnly(DateTime.now());
    final upcoming = (r[2] as List<Booking>)
        .where((b) => b.status != BookingStatus.cancelled && !b.date.isBefore(today))
        .length;
    return _Counts(reviews: r[0].length, friends: r[1].length, upcoming: upcoming);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = context.watch<AppState>().signedIn;
    if (_wasSignedIn != signedIn) {
      _wasSignedIn = signedIn;
      _counts = signedIn ? _loadCounts() : null;
    }
  }

  /// Opens a page of this tab; personal pages ask a guest to sign in first.
  Future<void> _open(String path, {bool personal = true}) async {
    if (personal && !await requireSignIn(context)) return;
    if (!mounted) return;
    await context.push(path);
    if (mounted && context.read<AppState>().signedIn) setState(() => _counts = _loadCounts());
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final profile = app.profile;
    final points = profile?.points ?? 0;

    return LargeTitlePage(
      title: tr('حسابي'),
      background: AppColors.grouped,
      onRefresh: app.signedIn
          ? () async {
              final c = _loadCounts();
              setState(() => _counts = c);
              await Future.wait([app.refreshProfile(), c]);
            }
          : null,
      children: [
        const SizedBox(height: 8),
        if (!app.signedIn)
          const SignInPrompt(title: tr('هلا بيك'), message: tr('سجّل دخول حتى تجمع نقاط، تحجز طاولات وتحفظ طلعاتك.'))
        else
          FutureBuilder<_Counts>(
            future: _counts,
            builder: (context, snap) => _ProfileHeader(
              profile: profile,
              counts: snap.data,
              onProfile: () => _open('/account/profile'),
              onPoints: () => _open('/account/wallet'),
              onReviews: () => _open('/account/reviews'),
              onFriends: () => _open('/account/friends'),
            ),
          ),
        if (app.profile?.isAdmin == true)
          CupertinoListSection.insetGrouped(
            backgroundColor: AppColors.grouped,
            children: [
              CupertinoListTile(
                leading: const TileIcon(AppIcons.person_badge_plus_fill, AppColors.accent),
                title: const Text(tr('إدارة التطبيق')),
                subtitle: const Text(tr('خلّي حساب صاحب مكان أو موظف')),
                trailing: const CupertinoListTileChevron(),
                onTap: () => context.push('/account/admin'),
              ),
            ],
          ),
        if (app.memberships.isNotEmpty)
          CupertinoListSection.insetGrouped(
            backgroundColor: AppColors.grouped,
            children: [
              CupertinoListTile(
                leading: const TileIcon(AppIcons.building_2_fill, Color(0xFFFF9500)),
                title: const Text(tr('لوحة المطعم')),
                subtitle: Text(app.memberships.map((m) => m.placeName).join(tr('، '))),
                trailing: const CupertinoListTileChevron(),
                onTap: () => context.push('/owner'),
              ),
            ],
          ),
        FutureBuilder<_Counts>(
          future: _counts,
          builder: (context, snap) {
            final c = snap.data;
            return CupertinoListSection.insetGrouped(
              backgroundColor: AppColors.grouped,
              header: const Text(tr('نشاطي')),
              children: [
                CupertinoListTile(
                  leading: const TileIcon(AppIcons.ticket_fill, Color(0xFF0A84FF)),
                  title: const Text(tr('حجوزاتي')),
                  additionalInfo: c == null || c.upcoming == 0 ? null : Text(trf('{0} جاية', [(c.upcoming)])),
                  trailing: const CupertinoListTileChevron(),
                  onTap: () => _open('/account/bookings'),
                ),
                CupertinoListTile(
                  leading: const TileIcon(AppIcons.star_fill, Color(0xFFFF9500)),
                  title: const Text(tr('تقييماتي')),
                  additionalInfo: c == null || c.reviews == 0 ? null : Text(formatCount(c.reviews)),
                  trailing: const CupertinoListTileChevron(),
                  onTap: () => _open('/account/reviews'),
                ),
                CupertinoListTile(
                  leading: const TileIcon(AppIcons.person_2_fill, Color(0xFF34C759)),
                  title: const Text(tr('ربعي')),
                  additionalInfo: c == null || c.friends == 0 ? null : Text(formatCount(c.friends)),
                  trailing: const CupertinoListTileChevron(),
                  onTap: () => _open('/account/friends'),
                ),
              ],
            );
          },
        ),
        CupertinoListSection.insetGrouped(
          backgroundColor: AppColors.grouped,
          header: const Text(tr('المكافآت')),
          children: [
            CupertinoListTile(
              leading: TileIcon(AppIcons.star_circle_fill, AppColors.accentInk),
              title: const Text(tr('محفظة النقاط')),
              additionalInfo: app.signedIn ? Text(formatCount(points)) : null,
              trailing: const CupertinoListTileChevron(),
              onTap: () => _open('/account/wallet'),
            ),
            CupertinoListTile(
              leading: const TileIcon(AppIcons.gift_fill, Color(0xFFAF52DE)),
              title: const Text(tr('المستويات والمزايا')),
              additionalInfo: Text(levelFor(points).title),
              trailing: const CupertinoListTileChevron(),
              onTap: () => _open('/account/levels', personal: false),
            ),
          ],
        ),
        CupertinoListSection.insetGrouped(
          backgroundColor: AppColors.grouped,
          children: [
            CupertinoListTile(
              leading: const TileIcon(AppIcons.gear_solid, Color(0xFF8E8E93)),
              title: const Text(tr('الإعدادات')),
              trailing: const CupertinoListTileChevron(),
              onTap: () => _open('/account/settings', personal: false),
            ),
            CupertinoListTile(
              leading: const TileIcon(AppIcons.question_circle_fill, Color(0xFF5856D6)),
              title: const Text(tr('المساعدة والدعم')),
              trailing: const CupertinoListTileChevron(),
              onTap: () => launchUrl(
                Uri.parse('mailto:${AppConfig.supportEmail}?subject=${Uri.encodeComponent('دعم وين نطلع')}'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Center(child: Text(tr('وين نطلع · بغداد'), style: Txt.caption)),
      ],
    );
  }
}

/// Avatar, name and level (opens the profile), then three counts that open their pages.
class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.profile,
    required this.counts,
    required this.onProfile,
    required this.onPoints,
    required this.onReviews,
    required this.onFriends,
  });

  final Profile? profile;
  final _Counts? counts;
  final VoidCallback onProfile;
  final VoidCallback onPoints;
  final VoidCallback onReviews;
  final VoidCallback onFriends;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final points = p?.points ?? 0;
    final c = counts;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Gap.pad),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Tappable(
            label: tr('الملف الشخصي'),
            onTap: onProfile,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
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
                          p == null ? '' : trf('{0} · عضو من {1}', [(levelFor(points).title), (formatMonthYear(p.createdAt))]),
                          style: Txt.footnote,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Icon(AppIcons.chevron_forward, size: 17, color: AppColors.chevron),
                ],
              ),
            ),
          ),
          Divider(height: 0.5, thickness: 0.5, indent: 16, endIndent: 16, color: AppColors.separator),
          IntrinsicHeight(
            child: Row(
              children: [
                _Stat(value: formatCount(points), label: tr('نقطة'), onTap: onPoints),
                VerticalDivider(width: 0.5, thickness: 0.5, indent: 12, endIndent: 12, color: AppColors.separator),
                _Stat(value: c == null ? '–' : formatCount(c.reviews), label: tr('تقييم'), onTap: onReviews),
                VerticalDivider(width: 0.5, thickness: 0.5, indent: 12, endIndent: 12, color: AppColors.separator),
                _Stat(value: c == null ? '–' : formatCount(c.friends), label: tr('بالربع'), onTap: onFriends),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.onTap});
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Tappable(
        label: '$value $label',
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Text(value, style: Txt.headline),
              Text(label, style: Txt.footnote),
            ],
          ),
        ),
      ),
    );
  }
}
