import 'dart:async';
import 'widgets/app_motion.dart';
import 'widgets/glass_surface.dart';
import 'widgets/yalla_widgets.dart' show nativeGlass, Tappable;
import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:yalla_netla3/config.dart';
import 'package:yalla_netla3/models/models.dart';
import 'screens/auth/recovery.dart';
import 'package:yalla_netla3/screens/auth/auth_screen.dart';
import 'screens/admin/dashboard.dart';
import 'screens/admin/admin_screen.dart';
import 'package:yalla_netla3/screens/admin/edit_mode.dart';
import 'package:yalla_netla3/screens/owner/owner_screen.dart';
import 'package:yalla_netla3/screens/owner/redeem_screen.dart';
import 'package:yalla_netla3/screens/owner/scan_screen.dart';
import 'package:yalla_netla3/screens/user/ask_screen.dart';
import 'package:yalla_netla3/screens/user/videos_screen.dart';
import 'package:yalla_netla3/screens/user/account_pages.dart';
import 'package:yalla_netla3/screens/user/account_screen.dart';
import 'package:yalla_netla3/screens/user/explore_screen.dart';
import 'package:yalla_netla3/screens/user/map_screen.dart';
import 'package:yalla_netla3/screens/user/place_screen.dart';
import 'package:yalla_netla3/screens/user/review_screen.dart';
import 'package:yalla_netla3/screens/user/search_screen.dart';
import 'package:yalla_netla3/screens/user/trips_screen.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';

import 'package:yalla_netla3/screens/user/rewards_screen.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';

import 'package:yalla_netla3/l10n/tr.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: AppConfig.supabaseUrl, anonKey: AppConfig.supabaseKey);
  repoRecoveryListener();
  await loadAppearance();
  await loadLanguage();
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

/// An iOS push (swipe from the edge to go back) for a page that lives inside a tab.
GoRoute _tabPage(String path, Widget child) =>
    GoRoute(path: path, pageBuilder: (_, s) => AppPage(key: s.pageKey, child: ReadingPane(child)));

String? _recoveryUser;
void repoRecoveryListener() {
  Supabase.instance.client.auth.onAuthStateChange.listen((event) {
    if (event.event == AuthChangeEvent.passwordRecovery && event.session != null) {
      _recoveryUser = event.session!.user.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _router.go('/reset-password?verified=1');
      });
      WidgetsBinding.instance.scheduleFrame();
    } else if (event.event == AuthChangeEvent.signedOut || event.event == AuthChangeEvent.userUpdated) {
      _recoveryUser = null;
    }
  }, onError: (Object error) {});
}

final _router = GoRouter(
  // Keeps the native Liquid Glass views (tab bar, glass buttons) under sheets and pages.
  observers: [CNTabBarRouteObserver()],
  routes: [
    StatefulShellRoute(
      navigatorContainerBuilder: AppTabs.buildContainer,
      pageBuilder: (context, state, shell) => AppPage(key: state.pageKey, child: NavShell(shell: shell)),
      branches: [
        StatefulShellBranch(observers: [
          CNTabBarRouteObserver()
        ], routes: [
          GoRoute(
              path: '/',
              pageBuilder: (_, s) =>
                  AppPage(key: s.pageKey, child: const ReadingPane(ExploreScreen(), limit: 960)))
        ]),
        StatefulShellBranch(observers: [
          CNTabBarRouteObserver()
        ], routes: [
          GoRoute(path: '/map', pageBuilder: (_, s) => AppPage(key: s.pageKey, child: const MapScreen()))
        ]),
        StatefulShellBranch(observers: [
          CNTabBarRouteObserver()
        ], routes: [
          GoRoute(
              path: '/ask',
              pageBuilder: (_, s) =>
                  AppPage(key: s.pageKey, child: const ReadingPane(AskScreen(), limit: 680)))
        ]),
        StatefulShellBranch(observers: [
          CNTabBarRouteObserver()
        ], routes: [
          GoRoute(
              path: '/rewards',
              pageBuilder: (_, s) =>
                  AppPage(key: s.pageKey, child: const ReadingPane(RewardsScreen(), limit: 740)),
              // Also here, so a page opened from Rewards goes back to Rewards.
              routes: [
                _tabPage('levels', const LevelsScreen(fromRewards: true)),
                _tabPage('history', const PointsHistoryScreen()),
              ])
        ]),
        StatefulShellBranch(observers: [
          CNTabBarRouteObserver()
        ], routes: [
          GoRoute(
            path: '/account',
            pageBuilder: (_, s) =>
                AppPage(key: s.pageKey, child: const ReadingPane(AccountScreen(), limit: 680)),
            // Pages of the account tab: pushed inside it, so the tab bar stays.
            routes: [
              _tabPage('profile', const ProfileScreen()),
              _tabPage('saved', const TripsScreen()),
              GoRoute(path: 'wallet', redirect: (_, __) => '/rewards'),
              _tabPage('levels', const LevelsScreen()),
              _tabPage('bookings', const BookingsScreen()),
              _tabPage('reviews', const MyReviewsScreen()),
              _tabPage('friends', const FriendsScreen()),
              _tabPage('settings', const SettingsScreen()),
              _tabPage('management',const WorkspaceGate(admin:true,child:AppDashboard())),
              GoRoute(path:'admin', pageBuilder:(_,s)=>AppPage(key:s.pageKey,
                child:ReadingPane(WorkspaceGate(admin:true,child:AdminScreen(initialVenue:s.uri.queryParameters['venue']))))),
            ],
          ),
        ]),
      ],
    ),
    // Old address of the saved places, before Rewards took its tab.
    GoRoute(path: '/trips', redirect: (_, __) => '/account/saved'),
    // Pushed over any screen, so back always returns to where the user was.
    GoRoute(
        path: '/review',
        pageBuilder: (_, s) => AppPage(key: s.pageKey, child: const ReadingPane(ReviewScreen(), limit: 740))),
    GoRoute(
      path: '/place/:id',
      pageBuilder: (_, s) =>
          AppPage(
              key: s.pageKey,
              // A link to another venue must not keep the previous venue's reviews and menu.
              child: ReadingPane(PlaceScreen(
                  key: ValueKey(s.pathParameters['id']), placeId: s.pathParameters['id']!))),
    ),
    GoRoute(
      path: '/search',
      pageBuilder: (_, s) {
        final q = s.uri.queryParameters;
        final cat = q['cat'];
        return AppPage(
          key: s.pageKey,
          child: ReadingPane(SearchScreen(
            initialQuery: q['q'] ?? '',
            initialCategory: cat == null ? null : PlaceCategory.parse(cat),
            initialMood: q['mood'] == null ? null : Mood.tryParse(q['mood']!),
            initialAmenity: q['amenity'] == null ? null : Amenity.tryParse(q['amenity']!),
            initialOpenNow: q['open'] == '1',
          )),
        );
      },
    ),
    GoRoute(
      path: '/auth',
      pageBuilder: (_, s) =>
          AppPage(key: s.pageKey, fullscreenDialog: true, child: const ReadingPane(AuthScreen(), limit: 480)),
    ),
    GoRoute(
        path: '/forgot',
        pageBuilder: (_, s) => AppPage(
            key: s.pageKey,
            child: ReadingPane(RecoveryPage(email: s.extra is String ? s.extra as String : ''), limit: 480))),
    GoRoute(
        path: '/reset-password',
        pageBuilder: (_, s) => AppPage(
            key: s.pageKey,
            child: ReadingPane(Builder(builder: (context) {
              final verified =
                  _recoveryUser != null && context.watch<AppState>().repo.currentUser?.id == _recoveryUser;
              return RecoveryPage(key: ValueKey(verified), verified: verified);
            }), limit: 480))),
    GoRoute(
        path: '/owner',
        pageBuilder: (_, s) {
          // With a venue: Outly's admin, from edit mode. Without: the signed-in owner or staff.
          final venue = s.uri.queryParameters['venue'];
          return AppPage(
              key: s.pageKey,
              child: ReadingPane(WorkspaceGate(admin: venue != null, child: OwnerScreen(venueId: venue)),
                  limit: 820));
        }),
    GoRoute(
      path: '/videos',
      pageBuilder: (_, s) => AppPage(key: s.pageKey, fullscreenDialog: true, child: const VideosScreen()),
    ),
    // The cashier's in-app scanner for guests' offer codes.
    GoRoute(
      path: '/scan',
      pageBuilder: (_, s) => AppPage(key: s.pageKey, fullscreenDialog: true, child: const WorkspaceGate(orAdmin: true, child:ScanCodeScreen())),
    ),
    // A guest's offer code, opened by scanning their QR (yallanetla3://app/redeem/CODE).
    GoRoute(
      path: '/redeem/:code',
      pageBuilder: (_, s) => AppPage(
        key: s.pageKey,
        fullscreenDialog: true,
        child: WorkspaceGate(orAdmin: true, child:RedeemScreen(code: s.pathParameters['code']!, placeId: s.extra as String?)),
      ),
    ),
  ],
);

const _languageKey = 'language';

/// Reads the saved app language before the first frame (Arabic until one is chosen).
Future<void> loadLanguage() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_languageKey) == AppLanguage.en.name) language.value = AppLanguage.en;
  } catch (_) {
    // first run or storage unavailable: Arabic
  }
  language.addListener(() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_languageKey, language.value.name);
    } catch (_) {}
  });
}

const _appearanceKey = 'appearance';

/// Reads the saved light/dark choice before the first frame.
Future<void> loadAppearance() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_appearanceKey);
    appearance.value = Appearance.values.firstWhere((a) => a.name == saved, orElse: () => Appearance.system);
  } catch (_) {
    // first run or storage unavailable: follow the system
  }
  appearance.addListener(() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_appearanceKey, appearance.value.name);
    } catch (_) {}
  });
}

class YallaApp extends StatefulWidget {
  const YallaApp({super.key});

  @override
  State<YallaApp> createState() => _YallaAppState();
}

class _YallaAppState extends State<YallaApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appearance.addListener(_syncBrightness);
    language.addListener(_syncLanguage);
    AppColors.isDark = _wantsDark();
  }

  @override
  void dispose() {
    appearance.removeListener(_syncBrightness);
    language.removeListener(_syncLanguage);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _backgrounded = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _backgrounded = true;
    }
    if (!_backgrounded || state != AppLifecycleState.resumed || !mounted) return;
    _backgrounded = false;
    final app = context.read<AppState>();
    if (app.signedIn) {
      unawaited(app.refreshProfile());
      unawaited(app.refreshMemberships());
      app.bookingsChanged();
    }
    unawaited(app.loadPlaces());
  }

  @override
  void didChangePlatformBrightness() => _syncBrightness();

  bool _wantsDark() => switch (appearance.value) {
        Appearance.dark => true,
        Appearance.light => false,
        Appearance.system => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
      };

  /// Colours are read while building, so a switch rebuilds every element
  /// (keeping all state: tabs, scroll positions, open pages).
  void _syncBrightness() {
    final dark = _wantsDark();
    if (dark == AppColors.isDark) return;
    setState(() => AppColors.isDark = dark);
    _rebuildAll();
  }

  void _syncLanguage() {
    setState(() {});
    _rebuildAll();
  }

  void _rebuildAll() {
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'اوتلي | outly',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Light/dark switches in one frame: our own colours change at once too.
      themeAnimationDuration: Duration.zero,
      scrollBehavior: const _IosScrollBehavior(),
      locale: isEn ? const Locale('en') : const Locale('ar', 'IQ'),
      supportedLocales: const [Locale('ar', 'IQ'), Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Status-bar icons that read on the canvas; photo headers override this.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppColors.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
        child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
                disableAnimations:
                    MediaQuery.disableAnimationsOf(context) || MediaQuery.reduceMotionOf(context)),
            child: TourStrip(child: child ?? const SizedBox())),
      ),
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

class NavShell extends StatelessWidget {
  const NavShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final items = [
      (0, AppIcons.home, AppIcons.home_fill, isEn ? 'Home' : 'الرئيسية'),
      (1, AppIcons.pin, AppIcons.pin_fill, isEn ? 'Map' : 'الخريطة'),
      (2, AppIcons.sparkles, AppIcons.sparkles, isEn ? 'Ask' : 'اسأل'),
      (3, AppIcons.rewards, AppIcons.rewards_fill, isEn ? 'Rewards' : 'المكافآت'),
      (4, AppIcons.user, AppIcons.user_fill, isEn ? 'Profile' : 'حسابي'),
    ];
    final mq = MediaQuery.of(context);
    final keyboard = mq.viewInsets.bottom > 0;
    final short = mq.size.height < 480;
    final native = nativeGlass;
    final inset = mq.padding.bottom + (short ? 2 : 6);
    final tabHeight = short ? 44.0 : 53.0;
    final bottom = inset + (native ? 68 : tabHeight + 14);
    final active = items.indexWhere((item) => item.$1 == shell.currentIndex);
    const symbols = ['house', 'mappin.circle', 'sparkles', 'bookmark', 'person'];
    final margin = mq.size.width < 360 ? 8.0 : 16.0;
    void navigate(int index) {
      HapticFeedback.selectionClick();
      shell.goBranch(index, initialLocation: shell.currentIndex == index);
    }

    return Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(children: [
          MediaQuery(
              data: mq.copyWith(
                  padding: mq.padding.copyWith(bottom: keyboard ? 0 : bottom),
                  viewPadding: mq.viewPadding.copyWith(bottom: bottom)),
              child: shell),
          if (!keyboard && native && active >= 0)
            Positioned(
                left: mq.padding.left,
                right: mq.padding.right,
                bottom: 0,
                child: Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: CNTabBar(
                            textDirection: Directionality.of(context),
                            tint: AppColors.accentInk,
                            currentIndex: active,
                            items: [
                              for (final (i, item) in items.indexed)
                                CNTabBarItem(
                                    label: item.$4,
                                    icon: CNSymbol(symbols[i]),
                                    activeIcon: CNSymbol(i == 2 ? symbols[i] : '${symbols[i]}.fill'))
                            ],
                            onTap: (i) => navigate(items[i].$1))))),
          if (!keyboard && (!native || active < 0))
            Positioned(
                left: mq.padding.left + margin,
                right: mq.padding.right + margin,
                bottom: inset,
                child: Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 530),
                        child: GlassSurface(
                            radius: 36,
                            child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Stack(children: [
                                  if (active >= 0)
                                    Positioned.fill(
                                        child: AnimatedAlign(
                                            alignment: AlignmentDirectional(active * 2 / (items.length - 1) - 1, 0),
                                            duration: mq.disableAnimations
                                                ? Duration.zero
                                                : const Duration(milliseconds: 290),
                                            curve: Curves.easeOutCubic,
                                            child: FractionallySizedBox(
                                                widthFactor: 1 / items.length,
                                                heightFactor: 1,
                                                child: DecoratedBox(
                                                    decoration: BoxDecoration(
                                                        borderRadius: BorderRadius.circular(32),
                                                        gradient: LinearGradient(
                                                            begin: Alignment.topCenter,
                                                            end: Alignment.bottomCenter,
                                                            colors: AppColors.isDark
                                                                ? const [Color(0x42ffffff), Color(0x26ffffff)]
                                                                : const [
                                                                    Color(0xbaffffff),
                                                                    Color(0x68ffffff)
                                                                  ]),
                                                        border: Border.all(
                                                            color: Colors.white.withValues(alpha: .18)),
                                                        boxShadow: const [
                                                      BoxShadow(color: Color(0x10000000), blurRadius: 8)
                                                    ]))))),
                                  Row(children: [
                                    for (final (index, icon, filled, label) in items)
                                      _tab(context, index, shell.currentIndex == index ? filled : icon, label, tabHeight, () => navigate(index))
                                  ])
                                ]))))))
        ]));
  }

  Widget _tab(
      BuildContext context, int index, IconData icon, String label, double height, VoidCallback onTap) {
    final selected = shell.currentIndex == index;
    final ink = AppColors.isDark ? Colors.white : (selected ? AppColors.accentInk : const Color(0xff10182a));
    return Expanded(
        child: Tappable(
            selected: selected,
            onTap: onTap,
            child: SizedBox(
                height: height,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  AnimatedScale(
                      scale: selected ? 1.09 : 1,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 170),
                      child: index == 2
                          ? DecoratedBox(
                              decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(18)),
                              child: const Padding(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                                  child: Icon(AppIcons.sparkles, size: 18, color: Color(0xffedfc72))))
                          : Icon(icon, size: 23, color: ink)),
                  const SizedBox(height: 3),
                  Flexible(
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label,
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                  color: ink))))
                ]))));
  }
}
