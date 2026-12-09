import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:yalla_netla3/config.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/screens/user/account_screen.dart';
import 'package:yalla_netla3/screens/auth/auth_screen.dart';
import 'package:yalla_netla3/screens/user/explore_screen.dart';
import 'package:yalla_netla3/screens/user/map_screen.dart';
import 'package:yalla_netla3/screens/owner/owner_screen.dart';
import 'package:yalla_netla3/screens/user/place_screen.dart';
import 'package:yalla_netla3/screens/user/review_screen.dart';
import 'package:yalla_netla3/screens/user/trips_screen.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: AppConfig.supabaseUrl, anonKey: AppConfig.supabaseKey);
  final repo = Repository();
  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: repo),
        ChangeNotifierProvider(create: (_) => AppState(repo)),
      ],
      child: const YallaApp(),
    ),
  );
}

final _router = GoRouter(
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => NavShell(shell: shell),
      branches: [
        StatefulShellBranch(routes: [GoRoute(path: '/', builder: (_, __) => const ExploreScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/map', builder: (_, __) => const MapScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/trips', builder: (_, __) => const TripsScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/review', builder: (_, __) => const ReviewScreen())]),
        StatefulShellBranch(routes: [GoRoute(path: '/account', builder: (_, __) => const AccountScreen())]),
      ],
    ),
    GoRoute(path: '/place/:id', builder: (_, s) => PlaceScreen(placeId: s.pathParameters['id']!)),
    GoRoute(path: '/auth', builder: (_, __) => const AuthScreen()),
    GoRoute(path: '/owner', builder: (_, __) => const OwnerScreen()),
  ],
);

class YallaApp extends StatelessWidget {
  const YallaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'يلا نطلع',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeMode: ThemeMode.dark,
      locale: const Locale('ar', 'IQ'),
      supportedLocales: const [Locale('ar', 'IQ'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: _router,
    );
  }
}

/// Floating pill-shaped bottom navigation from the mockup.
class NavShell extends StatelessWidget {
  const NavShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  // (outline icon, filled icon for the active tab, label)
  static const _items = [
    (Icons.search, Icons.search, 'استكشف'),
    (Icons.map_outlined, Icons.map, 'الخريطة'),
    (Icons.favorite_border, Icons.favorite, 'طلعاتي'),
    (Icons.chat_bubble_outline, Icons.chat_bubble, 'قيّم'),
    (Icons.account_circle_outlined, Icons.account_circle, 'حسابي'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Container(
          height: 66,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: AppColors.surface2.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(33),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: _NavItem(
                    icon: shell.currentIndex == i ? _items[i].$2 : _items[i].$1,
                    label: _items[i].$3,
                    active: shell.currentIndex == i,
                    onTap: () => shell.goBranch(i, initialLocation: i == shell.currentIndex),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.active, required this.onTap});

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(27),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 54,
          decoration: BoxDecoration(
            color: active ? AppColors.surfaceActive : Colors.transparent,
            borderRadius: BorderRadius.circular(27),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 24, color: active ? AppColors.accent : AppColors.textSoft),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                  color: active ? Colors.white : AppColors.textSoft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
