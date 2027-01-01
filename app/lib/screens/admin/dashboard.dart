import '../../widgets/outly.dart' show panel;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../l10n/tr.dart';
import '../../state/app_state.dart';
import '../../theme/yalla_theme.dart';
import '../../widgets/yalla_widgets.dart';
import '../venue/editor.dart';
import 'edit_mode.dart';
import 'management.dart';
import 'provision.dart';

/// Protect direct routes as well as the account menu. Dispose private screen
/// state immediately when the account or the assigned roles change.
class WorkspaceGate extends StatelessWidget {
  const WorkspaceGate({super.key, required this.child, this.admin = false, this.orAdmin = false});
  final Widget child;

  /// For admins only; [orAdmin] is for venue staff and admins.
  final bool admin, orAdmin;
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final isAdmin = app.profile?.isAdmin == true;
    final allowed = admin ? isAdmin : app.memberships.isNotEmpty || (orAdmin && isAdmin);
    if (app.signedIn && allowed) {
      final roles = admin ? 'admin' : app.memberships.map((m) => '${m.placeId}:${m.role}').join(',');
      return KeyedSubtree(key: ValueKey((app.viewerId, roles)), child: child);
    }
    return Scaffold(
        appBar: AppBar(leading: BackButton(onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/account');
          }
        })),
        body: SafeArea(
            child: Center(
                child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: !app.signedIn
                        ? SignInPrompt(
                            title: isEn ? 'Sign in' : 'تسجيل الدخول',
                            message: isEn
                                ? 'Use the account linked to this page.'
                                : 'سجّل بالحساب المرتبط بهاي الصفحة.')
                        : Column(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.lock_outline, size: 36),
                            const SizedBox(height: 12),
                            Text(
                                admin
                                    ? (isEn
                                        ? 'Only Outly administrators have access.'
                                        : 'هاي الصفحة لإدارة أوتلي فقط.')
                                    : (isEn
                                        ? 'No venue is linked to this account.'
                                        : 'ماكو مكان مرتبط بحسابك. إذا انضافتلك صلاحية، حدّث الحساب.'),
                                textAlign: TextAlign.center,
                                style: Txt.headline),
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                                icon: const Icon(Icons.refresh),
                                onPressed: () async {
                                  await Future.wait(
                                      [app.refreshProfile(), app.refreshMemberships(), app.refreshPlaces()]);
                                },
                                label: Text(isEn ? 'Refresh access' : 'تحديث الصلاحيات'))
                          ])))));
  }
}

class AppDashboard extends StatefulWidget {
  const AppDashboard({super.key});
  @override
  State<AppDashboard> createState() => _AppDashboardState();
}

class _AppDashboardState extends State<AppDashboard> {
  late Future<Map<String, dynamic>> data = repoOf(context).managementSummary();
  String? selected;
  void reload() {
    if (mounted) setState(() => data = repoOf(context).managementSummary());
  }

  Future<void> refresh() async {
    final app = context.read<AppState>();
    reload();
    await Future.wait(
        [app.refreshProfile(), app.refreshPlaces(), data.then<void>((_) {}).catchError((Object _) {})]);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final venue = selected == null ? null : app.placeById(selected!);
    return Scaffold(
        appBar: AppBar(title: Text(isEn ? 'Outly administration' : 'إدارة تطبيق أوتلي')),
        body: SafeArea(
            top: false,
            child: RefreshIndicator.adaptive(
                onRefresh: refresh,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    children: [
                      const TourCard(),
                      ManagementPanel(
                          data: data,
                          retry: reload,
                          venues: app.places,
                          selected: venue?.id,
                          select: (id) => setState(() => selected = id)),
                      if (app.placesError != null)
                        ErrorRetry(message: app.placesError!, onRetry: app.refreshPlaces),
                      if (venue != null)
                        Container(
                            margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                            padding: const EdgeInsets.all(14),
                            decoration: panel(),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${venue.name} · ${venue.area}', style: Txt.headline),
                              const SizedBox(height: 6),
                              Text(
                                  venue.acceptsBookings
                                      ? (isEn ? 'Online bookings enabled' : 'الحجز عبر التطبيق متاح')
                                      : (isEn
                                          ? 'Link an active owner or staff member to accept bookings.'
                                          : 'اربط حساب مالك أو موظف مفعّل حتى يستقبل الحجوزات.'),
                                  style: Txt.secondary),
                              const SizedBox(height: 8),
                              Wrap(spacing: 8, children: [
                                TextButton.icon(
                                    onPressed: () => context.push('/place/${venue.id}'),
                                    icon: const Icon(Icons.visibility_outlined),
                                    label: Text(isEn ? 'Preview' : 'معاينة')),
                                TextButton.icon(
                                    onPressed: () => editVenue(context, venue),
                                    icon: const Icon(Icons.edit_outlined),
                                    label: Text(isEn ? 'Edit listing' : 'تعديل المعلومات')),
                                TextButton.icon(
                                    onPressed: () async {
                                      await context
                                          .push('/account/admin?venue=${Uri.encodeQueryComponent(venue.id)}');
                                      if (mounted) reload();
                                    },
                                    icon: const Icon(Icons.person_add_alt),
                                    label: Text(isEn ? 'Link existing account' : 'ربط حساب موجود'))
                              ])
                            ])),
                      DirectoryActions(
                          selected: venue?.id,
                          onAdded: (id) {
                            selected = id;
                            reload();
                          },
                          onLinked: refresh),
                    ]))));
  }
}
