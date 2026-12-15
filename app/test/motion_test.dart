import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:yalla_netla3/widgets/app_motion.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('Page follows the back gesture and can cancel or finish in $direction', (tester) async {
      final router = GoRouter(routes: [
        GoRoute(
            path: '/',
            pageBuilder: (_, s) => AppPage(key: s.pageKey, child: const Scaffold(body: Text('first')))),
        GoRoute(
            path: '/page',
            pageBuilder: (_, s) => AppPage(key: s.pageKey, child: const Scaffold(body: Text('next')))),
        GoRoute(
            path: '/modal',
            pageBuilder: (_, s) =>
                AppPage(key: s.pageKey, fullscreenDialog: true, child: const Scaffold(body: Text('modal')))),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => Directionality(textDirection: direction, child: child!)));
      final rtl = direction == TextDirection.rtl;
      final sign = rtl ? -1.0 : 1.0;
      router.push('/page');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));
      final next = find.byType(Scaffold).last;
      expect(tester.getTopLeft(next).dx * sign, greaterThan(0));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(next).dx, closeTo(0, .1));
      final start = Offset(rtl ? 798 : 2, 275);
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(Offset(30 * sign, 0));
      await gesture.moveBy(Offset(135 * sign, 0));
      await tester.pump();
      expect(tester.getTopLeft(next).dx * sign, greaterThan(80));
      await gesture.moveBy(Offset(-110 * sign, 0));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('next'), findsOneWidget);
      await tester.dragFrom(start, Offset(650 * sign, 0));
      await tester.pumpAndSettle();
      expect(find.text('first'), findsOneWidget);
      router.push('/modal');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.getTopLeft(find.byType(Scaffold).last).dy, greaterThan(0));
      await tester.pumpAndSettle();
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('first'), findsOneWidget);
    });
  }
  testWidgets('Fast tab reversals retain scroll and ignore hidden input', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final index = ValueNotifier(0);
    addTearDown(index.dispose);
    final pages = [
      ListView(controller: scroll, children: const [SizedBox(height: 2000, child: Text('home'))]),
      const Center(child: Text('map')),
      const Center(child: Text('saved')),
    ];
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ValueListenableBuilder<int>(
                valueListenable: index, builder: (_, i, __) => AppTabs(index: i, children: pages)))));
    scroll.jumpTo(312);
    await tester.pump();
    for (final i in [1, 0, 2, 1, 2, 0, 1]) {
      index.value = i;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 65));
    }
    expect(find.text('map').hitTestable(), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('saved'), findsNothing);
    index.value = 0;
    await tester.pumpAndSettle();
    expect(scroll.offset, 312);
    expect(find.text('map'), findsNothing);
  });
  testWidgets('Reduce Motion skips tab, section, sheet and page animations', (tester) async {
    Widget screen(int i) => Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: AppTabs(index: i, children: const [
              Text('a'),
              SectionReveal(child: Text('b')),
            ])));
    await tester.pumpWidget(screen(0));
    await tester.pumpWidget(screen(1));
    expect(find.text('a'), findsNothing);
    final ctx = tester.element(find.text('b'));
    expect(sheetMotion(ctx).duration, Duration.zero);
    final route = const AppPage(child: SizedBox()).createRoute(ctx) as PageRoute;
    expect(route.transitionDuration, Duration.zero);
    expect(route.reverseTransitionDuration, Duration.zero);
  });
}
