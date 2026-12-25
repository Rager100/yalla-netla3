import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Material, MaterialType;
import 'package:go_router/go_router.dart';
import 'glass_surface.dart';

/// Keep Cupertino's edge gesture, parallax and RTL handling on every platform.
class AppPage<T> extends CupertinoPage<T> {
  const AppPage({required super.child, super.key, super.fullscreenDialog});

  @override
  Route<T> createRoute(BuildContext context) => _AppRoute<T>(
      this, context.getInheritedWidgetOfExactType<MediaQuery>()?.data.disableAnimations ?? false);
}

class _AppRoute<T> extends PageRoute<T> with CupertinoRouteTransitionMixin<T> {
  _AppRoute(AppPage<T> page, this.reduced) : super(settings: page, fullscreenDialog: page.fullscreenDialog);
  final bool reduced;

  @override
  bool get maintainState => true;
  @override
  String? get title => null;
  @override
  Widget buildContent(BuildContext context) => GlassBackdrop(
      // Text on Cupertino pages needs a Material above it, or it shows the red fallback style.
      child: Material(type: MaterialType.transparency, child: (settings as AppPage<T>).child));

  @override
  Duration get transitionDuration =>
      reduced ? Duration.zero : Duration(milliseconds: fullscreenDialog ? 400 : 380);
  @override
  Duration get reverseTransitionDuration => reduced ? Duration.zero : const Duration(milliseconds: 320);
}

AnimationStyle sheetMotion(BuildContext context) => MediaQuery.disableAnimationsOf(context)
    ? AnimationStyle.noAnimation
    : const AnimationStyle(
        duration: Duration(milliseconds: 340), reverseDuration: Duration(milliseconds: 270));

/// The branch navigators stay mounted. Only the two visible layers paint,
/// and only the selected branch receives input or runs its own tickers.
class AppTabs extends StatefulWidget {
  const AppTabs({super.key, required this.index, required this.children});
  final int index;
  final List<Widget> children;

  static Widget buildContainer(BuildContext context, StatefulNavigationShell shell, List<Widget> children) =>
      AppTabs(index: shell.currentIndex, children: children);

  @override
  State<AppTabs> createState() => _AppTabsState();
}

class _AppTabsState extends State<AppTabs> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  late final _progress = _controller.drive(CurveTween(curve: Curves.easeInOutCubic));
  late int _base = widget.index;
  late int _top = widget.index;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) {
      _controller.stop();
      _base = _top = widget.index;
    }
  }

  @override
  void didUpdateWidget(AppTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.index;
    if (oldWidget.index == next) return;
    if (_reduced) {
      _base = _top = next;
    } else if (_base != _top && next == _base) {
      _controller.reverse().then(_finish);
    } else if (_base != _top && next == _top) {
      _controller.forward().then(_finish);
    } else {
      // On a third tap, keep the more visible tab behind the new one.
      if (_controller.value >= .5) _base = _top;
      _top = next;
      _controller.forward(from: 0).then(_finish);
    }
  }

  void _finish(void _) {
    if (mounted && !_controller.isAnimating) setState(() => _base = _top = widget.index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        for (int i = 0; i < widget.children.length; i++)
          if (i != _top) _branch(i),
        _branch(_top),
      ]);

  Widget _branch(int i) {
    final active = i == widget.index;
    final entering = i == _top && _base != _top;
    return Offstage(
      key: ValueKey(i),
      offstage: i != _top && i != _base,
      child: IgnorePointer(
          ignoring: !active,
          child: ExcludeFocus(
            excluding: !active,
            child: ExcludeSemantics(
              excluding: !active,
              child: FadeTransition(
                opacity: entering ? _progress : kAlwaysCompleteAnimation,
                child: SlideTransition(
                  textDirection: Directionality.of(context),
                  position: entering
                      ? _progress
                          .drive(Tween(begin: Offset(_top > _base ? .035 : -.035, 0), end: Offset.zero))
                      : const AlwaysStoppedAnimation(Offset.zero),
                  child: TickerMode(enabled: active, child: RepaintBoundary(child: widget.children[i])),
                ),
              ),
            ),
          )),
    );
  }
}

/// Reveal new section content without keeping a second copy of a long list.
class SectionReveal extends StatelessWidget {
  const SectionReveal({super.key, required this.child, this.sliver = false});
  final Widget child;
  final bool sliver;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 230),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, t, body) => sliver
          ? SliverOpacity(opacity: t, sliver: body)
          : Transform.translate(offset: Offset(0, 7 * (1 - t)), child: Opacity(opacity: t, child: body)),
    );
  }
}
