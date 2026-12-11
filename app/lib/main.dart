import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:yalla_netla3/config.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/screens/auth/auth_screen.dart';
import 'package:yalla_netla3/screens/owner/owner_screen.dart';
import 'package:yalla_netla3/screens/owner/redeem_screen.dart';
import 'package:yalla_netla3/screens/user/ask_screen.dart';
import 'package:yalla_netla3/screens/user/videos_screen.dart';
import 'package:yalla_netla3/screens/user/account_screen.dart';
import 'package:yalla_netla3/screens/user/explore_screen.dart';
import 'package:yalla_netla3/screens/user/map_screen.dart';
import 'package:yalla_netla3/screens/user/place_screen.dart';
import 'package:yalla_netla3/screens/user/review_screen.dart';
import 'package:yalla_netla3/screens/user/search_screen.dart';
import 'package:yalla_netla3/screens/user/trips_screen.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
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
    GoRoute(
      path: '/place/:id',
      pageBuilder: (_, s) => CupertinoPage(key: s.pageKey, child: PlaceScreen(placeId: s.pathParameters['id']!)),
    ),
    GoRoute(
      path: '/search',
      pageBuilder: (_, s) {
        final q = s.uri.queryParameters;
        final cat = q['cat'];
        return CupertinoPage(
          key: s.pageKey,
          child: SearchScreen(
            initialQuery: q['q'] ?? '',
            initialCategory: cat == null ? null : PlaceCategory.parse(cat),
            initialMood: q['mood'] == null ? null : Mood.tryParse(q['mood']!),
            initialAmenity: q['amenity'] == null ? null : Amenity.tryParse(q['amenity']!),
            initialOpenNow: q['open'] == '1',
          ),
        );
      },
    ),
    GoRoute(
      path: '/auth',
      pageBuilder: (_, s) => CupertinoPage(key: s.pageKey, fullscreenDialog: true, child: const AuthScreen()),
    ),
    GoRoute(path: '/owner', pageBuilder: (_, s) => CupertinoPage(key: s.pageKey, child: const OwnerScreen())),
    GoRoute(
      path: '/ask',
      pageBuilder: (_, s) => CupertinoPage(key: s.pageKey, fullscreenDialog: true, child: const AskScreen()),
    ),
    GoRoute(
      path: '/videos',
      pageBuilder: (_, s) => CupertinoPage(key: s.pageKey, fullscreenDialog: true, child: const VideosScreen()),
    ),
    // A guest's offer code, opened by scanning their QR (yallanetla3://app/redeem/CODE).
    GoRoute(
      path: '/redeem/:code',
      pageBuilder: (_, s) => CupertinoPage(
        key: s.pageKey,
        fullscreenDialog: true,
        child: RedeemScreen(code: s.pathParameters['code']!),
      ),
    ),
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
      scrollBehavior: const _IosScrollBehavior(),
      locale: const Locale('ar', 'IQ'),
      supportedLocales: const [Locale('ar', 'IQ'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Dark status-bar icons on the white UI; photo headers override this.
      builder: (context, child) =>
          AnnotatedRegion<SystemUiOverlayStyle>(value: SystemUiOverlayStyle.dark, child: child ?? const SizedBox()),
      routerConfig: _router,
    );
  }
}

/// iPhone scrolling everywhere (also on Android and web): rubber-band
/// overscroll, which pull-to-refresh relies on.
class _IosScrollBehavior extends MaterialScrollBehavior {
  const _IosScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}

/// iOS tab bar: translucent white with blur, black active tab, filled icon when active.
class NavShell extends StatelessWidget {
  const NavShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  // (icon, active icon, label)
  static const _items = [
    (CupertinoIcons.house, CupertinoIcons.house_fill, 'الرئيسية'),
    (CupertinoIcons.map, CupertinoIcons.map_fill, 'الخريطة'),
    (CupertinoIcons.heart, CupertinoIcons.heart_fill, 'طلعاتي'),
    (CupertinoIcons.square_pencil, CupertinoIcons.square_pencil_fill, 'قيّم'),
    (CupertinoIcons.person_crop_circle, CupertinoIcons.person_crop_circle_fill, 'حسابي'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Content scrolls under the translucent bar; screens pad by MediaQuery.
      extendBody: true,
      body: shell,
      bottomNavigationBar: CupertinoTabBar(
        currentIndex: shell.currentIndex,
        activeColor: AppColors.label,
        inactiveColor: AppColors.secondary,
        iconSize: 26,
        backgroundColor: const Color(0xF0FFFFFF),
        border: const Border(top: BorderSide(color: Color(0x4D000000), width: 0.0)),
        onTap: (i) {
          HapticFeedback.selectionClick();
          shell.goBranch(i, initialLocation: i == shell.currentIndex);
        },
        items: [
          for (final (icon, active, label) in _items)
            BottomNavigationBarItem(icon: Icon(icon), activeIcon: Icon(active), label: label),
        ],
      ),
    );
  }
}
