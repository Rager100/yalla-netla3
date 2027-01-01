import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:yalla_netla3/config.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/widgets/member_card.dart';
import 'package:yalla_netla3/widgets/outly.dart';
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
  String? _viewer;
  int? _bookingRevision;

  Future<_Counts> _loadCounts() async {
    final repo = repoOf(context);
    final r = await Future.wait([repo.myReviews(), repo.following(), repo.myBookings()]);
    final today = dateOnly(baghdadNow());
    final upcoming =
        (r[2] as List<Booking>).where((b) => b.status != BookingStatus.cancelled && !b.attended && !b.date.isBefore(today)).length;
    return _Counts(reviews: r[0].length, friends: r[1].length, upcoming: upcoming);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = context.watch<AppState>();
    final viewer = app.viewerId;
    if (_viewer != viewer || _bookingRevision != app.bookingRevision) {
      _bookingRevision = app.bookingRevision;
      _viewer = viewer;
      _counts = viewer != null ? _loadCounts() : null;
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
    final content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 6, 16, 28 + MediaQuery.paddingOf(context).bottom),
        children: [
          OutlyHeader(
              trailing: IconButton(
                  tooltip: isEn ? 'Settings' : 'الإعدادات',
                  onPressed: () => _open('/account/settings', personal: false),
                  icon: const Icon(Icons.settings_outlined))),
          if (!app.signedIn) ...[
            const SizedBox(height: 18),
            SignInPrompt(
                title: isEn ? 'Welcome' : 'هلا بيك',
                message: isEn
                    ? 'Sign in for rewards, bookings and saved places.'
                    : 'سجّل دخول حتى تجمع نقاط، تحجز طاولات وتحفظ طلعاتك.'),
          ] else if (profile != null) ...[
            MemberIdentity(profile, onEdit: () => _open('/account/profile')),
            MemberCard(profile.points),
          ] else if (app.profileError != null)
            ErrorRetry(message: app.profileError!, onRetry: app.refreshProfile)
          else
            const Padding(padding: EdgeInsets.all(24), child: CupertinoActivityIndicator()),
          const SizedBox(height: 22),
          Text(isEn ? 'My activity' : 'نشاطي', style: Txt.title2),
          const SizedBox(height: 10),
          FutureBuilder<_Counts>(
              key: ValueKey(_viewer),
              future: _counts,
              builder: (context, snap) {
                final c = snap.data;
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (icon, label, count, path) in [
                    (Icons.calendar_today_outlined, isEn ? 'Upcoming' : 'حجوزاتي', c?.upcoming, 'bookings'),
                    (Icons.star_outline_rounded, isEn ? 'Reviews' : 'تقييماتي', c?.reviews, 'reviews'),
                    (Icons.people_outline, isEn ? 'Friends' : 'ربعي', c?.friends, 'friends')
                  ])
                    Expanded(
                        child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Container(
                                decoration: panel(),
                                child: InkWell(
                                    onTap: () => _open('/account/$path'),
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                                        child: Column(children: [
                                          Icon(icon, color: AppColors.accentInk),
                                          if (app.signedIn)
                                            Text(count == null ? '–' : formatCount(count), style: Txt.title3),
                                          const SizedBox(height: 3),
                                          Text(label, style: Txt.footnote, textAlign: TextAlign.center)
                                        ]))))))
                ]);
              }),
          const SizedBox(height: 22),
          Text(isEn ? 'My account' : 'حسابي', style: Txt.title2),
          const SizedBox(height: 10),
          Container(
              decoration: panel(),
              clipBehavior: Clip.antiAlias,
              child: Material(
                  type: MaterialType.transparency,
                  child: Column(children: [
                    if (profile?.isAdmin == true)
                      _row(Icons.admin_panel_settings_outlined, isEn?'Outly administration':'إدارة تطبيق أوتلي',
                          () => _open('/account/management'),
                          subtitle:isEn?'Directory, access and reports':'الأماكن والحسابات والبلاغات'),
                    if (profile?.isAdmin == true)
                      _row(Icons.edit_outlined, isEn ? 'Edit the app in place' : 'عدّل التطبيق من داخله', () {
                        app.setTour(on: true);
                        context.go('/');
                      },
                          subtitle: isEn
                              ? 'Walk through it as a guest, with edit buttons'
                              : 'تمشي بيه مثل الزبون، وأزرار التعديل گدامك'),
                    if (app.memberships.isNotEmpty)
                      _row(Icons.storefront, app.memberships.any((m)=>m.role=='owner')
                          ? (isEn?'My business':'إدارة مشروعي') : (isEn?'Staff desk':'لوحة الموظف'),
                          () => _open('/owner'),
                          subtitle:app.memberships.map((m) => m.placeName).join('، ')),
                    _row(Icons.bookmark_border, isEn ? 'Saved places & trips' : 'المحفوظات والطلعات',
                        () => _open('/account/saved')),
                    _row(Icons.rate_review_outlined, isEn ? 'Review a place' : 'قيّم مكان', () => context.push('/review')),
                    _row(Icons.play_circle_outline, isEn ? 'Venue videos' : 'فيديوهات الأماكن', () => context.push('/videos')),
                    if (!app.signedIn) _row(Icons.toll, isEn ? 'Rewards' : 'المكافآت', () => context.go('/rewards')),
                    _row(Icons.workspace_premium_outlined, isEn ? 'Levels & benefits' : 'المستويات والمزايا',
                        () => _open('/account/levels', personal: false)),
                    _row(Icons.settings_outlined, isEn ? 'Settings' : 'الإعدادات',
                        () => _open('/account/settings', personal: false)),
                    _row(Icons.privacy_tip_outlined,isEn?'Privacy policy':'سياسة الخصوصية',()=>launchUrl(Uri.parse('https://outly-support-iraq.gabledblossom33.chatgpt.site/privacy/'))),
                    _row(Icons.help_outline, isEn ? 'Help & support' : 'المساعدة والدعم',
                        () => launchUrl(Uri.parse('mailto:${AppConfig.supportEmail}?subject=Outly'))),
                  ]))),
        ]);
    return Scaffold(
        body: SafeArea(
            bottom: false,
            child: !app.signedIn
                ? content
                : RefreshIndicator.adaptive(
                    onRefresh: () async {
                      final c = _loadCounts();
                      setState(() => _counts = c);
                      await Future.wait([app.refreshProfile(), app.refreshMemberships(), c]);
                    },
                    child: content)));
  }

  Widget _row(IconData icon, String title, VoidCallback onTap, {String? subtitle}) => ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppColors.accentInk, size: 21),
      title: Text(title, style: Txt.callout),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: Icon(Icons.chevron_right, color: AppColors.secondary, size: 19));
}
