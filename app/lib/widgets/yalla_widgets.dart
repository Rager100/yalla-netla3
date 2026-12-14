import 'dart:ui' show ImageFilter;

import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/l10n/tr.dart';

// ─────────────────────────────────────────────────────────────── helpers

/// The iPhone app (not the web, where Apple's native views don't exist).
bool get onIOSApp => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// iOS 26+: Liquid Glass bars and buttons drawn by UIKit.
bool get nativeGlass => onIOSApp && PlatformVersion.shouldUseNativeGlass;

/// Apple's own controls (switches, segmented controls) where the system draws them in glass.
bool get nativeControls => onIOSApp && PlatformVersion.shouldUseNativeControls;

/// SF Symbols, drawn by iOS.
bool get nativeSymbols => onIOSApp && PlatformVersion.supportsSFSymbols;


void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, textAlign: TextAlign.center),
      duration: const Duration(milliseconds: 2400),
    ));
}

void toastError(BuildContext context, Object error) => toast(context, friendlyError(error));

/// Repository lookup that is safe in initState, build and callbacks alike.
Repository repoOf(BuildContext context) => Provider.of<Repository>(context, listen: false);

/// If the user is a guest, opens the sign-in screen. Returns true once signed in.
Future<bool> requireSignIn(BuildContext context) async {
  if (context.read<AppState>().signedIn) return true;
  await context.push('/auth');
  if (!context.mounted) return false;
  return context.read<AppState>().signedIn;
}

/// (tint, ink) for a category.
(Color, Color) categoryColors(PlaceCategory c) => switch (c) {
      PlaceCategory.restaurant => (AppColors.catFood, AppColors.catFoodInk),
      PlaceCategory.cafe => (AppColors.catCafe, AppColors.catCafeInk),
      PlaceCategory.entertainment => (AppColors.catFun, AppColors.catFunInk),
    };

/// iOS-style sheet: grabber, a title row with a close button, scrollable body.
Future<T?> showAppSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Gap.pad, 0, Gap.pad, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: Txt.title3)),
                CloseCircleButton(onTap: () => Navigator.of(ctx).maybePop()),
              ],
            ),
            const SizedBox(height: 12),
            builder(ctx),
          ],
        ),
      ),
    ),
  );
}

/// iOS action sheet asking to confirm a destructive action. True when confirmed.
Future<bool> confirmDestructive(BuildContext context, {required String title, required String action, String? message}) async {
  if (onIOSApp) {
    // The system's own action sheet (Liquid Glass on iOS 26+).
    final yes = await CNActionSheet.show<bool>(
      context: context,
      title: title,
      message: message,
      actions: [CNActionSheetAction(label: action, value: true, isDestructive: true)],
      cancelLabel: tr('إلغاء'),
    );
    return yes == true;
  }
  final m = message;
  final yes = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (ctx) => CupertinoActionSheet(
      title: Text(title),
      message: m == null ? null : Text(m),
      actions: [
        CupertinoActionSheetAction(
          isDestructiveAction: true,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
      cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx, false), child: const Text(tr('إلغاء'))),
    ),
  );
  return yes == true;
}

// ─────────────────────────────────────────────────────────────── primitives

/// iOS press feedback: the child dims while pressed. No Material ripple.
class Tappable extends StatefulWidget {
  const Tappable({super.key, required this.child, this.onTap, this.label, this.selected});

  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final bool? selected;

  @override
  State<Tappable> createState() => _TappableState();
}

class _TappableState extends State<Tappable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: widget.onTap,
        child: AnimatedOpacity(
          opacity: _down ? 0.55 : 1,
          duration: Duration(milliseconds: _down ? 60 : 180),
          child: widget.child,
        ),
      ),
    );
  }
}

class CloseCircleButton extends StatelessWidget {
  const CloseCircleButton({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (nativeGlass) {
      return SizedBox(
        width: 44,
        height: 44,
        child: CNButton.icon(
          icon: CNSymbol('xmark', size: 15, weight: CNSymbolWeight.semibold, color: AppColors.label),
          config: const CNButtonConfig(style: CNButtonStyle.glass),
          semanticLabel: tr('إغلاق'),
          onPressed: onTap,
        ),
      );
    }
    return Tappable(
      label: tr('إغلاق'),
      onTap: onTap,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: AppColors.fill, shape: BoxShape.circle),
            child: Icon(AppIcons.xmark, size: 15, color: AppColors.secondary),
          ),
        ),
      ),
    );
  }
}

/// Round button floating over photos or the map: Liquid Glass on iOS 26+
/// when given an SF Symbol, a white circle otherwise.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.size = 38,
    this.symbol,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final double size;

  /// SF Symbol drawn by iOS (with glass) instead of [icon].
  final String? symbol;

  @override
  Widget build(BuildContext context) {
    final sf = symbol;
    if (sf != null && nativeGlass) {
      return SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: SizedBox(
            width: 44,
            height: 44,
            child: CNButton.icon(
              icon: CNSymbol(sf, size: 17, weight: CNSymbolWeight.semibold, color: color ?? AppColors.label),
              config: const CNButtonConfig(style: CNButtonStyle.glass),
              enabled: onTap != null,
              semanticLabel: label,
              onPressed: onTap ?? () {},
            ),
          ),
        ),
      );
    }
    return Tappable(
      label: label,
      onTap: onTap,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 10, offset: Offset(0, 2))],
            ),
            child: Icon(icon, size: size * 0.5, color: color ?? AppColors.label),
          ),
        ),
      ),
    );
  }
}

/// Network photo with a tinted placeholder and a short fade-in.
class PlaceImage extends StatelessWidget {
  const PlaceImage({super.key, required this.url, this.fallback, this.width, this.height, this.radius = 0});

  final String? url;
  final Color? fallback;
  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(color: Color.alphaBlend((fallback ?? AppColors.fill).withValues(alpha: 0.30), AppColors.fill));
    final u = url;
    final Widget child = u == null
        ? placeholder
        : LayoutBuilder(builder: (context, c) {
            final w = width ?? (c.maxWidth.isFinite ? c.maxWidth : 400);
            return Image.network(
              sizedPhoto(u, w, MediaQuery.devicePixelRatioOf(context)),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              frameBuilder: (context, img, frame, sync) => sync
                  ? img
                  : Stack(fit: StackFit.expand, children: [
                      placeholder,
                      AnimatedOpacity(
                        opacity: frame == null ? 0 : 1,
                        duration: const Duration(milliseconds: 250),
                        child: img,
                      ),
                    ]),
              errorBuilder: (_, __, ___) => placeholder,
            );
          });
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: width, height: height, child: child),
    );
  }
}

/// Five stars, partially filled, filling from the reading start.
class Stars extends StatelessWidget {
  const Stars({super.key, required this.value, this.size = 13});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 5; i++)
            Padding(
              padding: EdgeInsetsDirectional.only(end: i == 4 ? 0 : 1.5),
              child: SizedBox(
                width: size,
                height: size,
                child: Stack(
                  children: [
                    Icon(AppIcons.star_fill, size: size, color: AppColors.starEmpty),
                    ClipRect(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: (value - i).clamp(0.0, 1.0),
                        child: Icon(AppIcons.star_fill, size: size, color: AppColors.star),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "4.9 ★★★★★ (1,240)" — the number is always shown, colour is never the only cue.
class RatingRow extends StatelessWidget {
  const RatingRow({super.key, required this.value, this.count, this.size = 13});

  final double value;
  final int? count;
  final double size;

  @override
  Widget build(BuildContext context) {
    final n = count;
    if (n == 0) {
      // A place nobody has reviewed yet: no stars and no "0.0".
      return Semantics(
        label: tr('مكان جديد، بعده بلا تقييمات'),
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(tr('جديد'), style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: AppColors.accentInk)),
            const SizedBox(width: 5),
            Text(tr('· بعده بلا تقييمات'), style: TextStyle(fontSize: size, color: AppColors.secondary)),
          ],
        ),
      );
    }
    return Semantics(
      label: trf('التقييم {0} من 5{1}', [(value.toStringAsFixed(1)), (n == null ? '' : trf('، {0} تقييم', [(formatCount(n))]))]),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value.toStringAsFixed(1), style: TextStyle(fontSize: size, fontWeight: FontWeight.w700)),
          const SizedBox(width: 5),
          Stars(value: value, size: size),
          if (n != null) ...[
            const SizedBox(width: 5),
            Text('(${formatCount(n)})', style: TextStyle(fontSize: size, color: AppColors.secondary)),
          ],
        ],
      ),
    );
  }
}

/// Save / unsave a place. Asks guests to sign in first.
class HeartButton extends StatelessWidget {
  const HeartButton({super.key, required this.place, this.size = 34, this.glass = false});

  final Place place;
  final double size;

  /// Liquid Glass on iOS 26+ (for page headers; cards in lists stay Flutter-drawn).
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final fav = context.watch<AppState>().favorites.contains(place.id);
    final label = fav ? trf('شيل {0} من المحفوظات', [(place.name)]) : trf('احفظ {0}', [(place.name)]);
    Future<void> toggle() async {
      HapticFeedback.lightImpact();
      if (!await requireSignIn(context) || !context.mounted) return;
      try {
        await context.read<AppState>().toggleFavorite(place.id);
      } catch (e) {
        if (context.mounted) toastError(context, e);
      }
    }

    if (glass && nativeGlass) {
      return SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: SizedBox(
            width: 44,
            height: 44,
            child: CNButton.icon(
              icon: CNSymbol(fav ? 'heart.fill' : 'heart', size: 17, weight: CNSymbolWeight.semibold,
                  color: fav ? AppColors.heart : AppColors.label),
              config: const CNButtonConfig(style: CNButtonStyle.glass),
              semanticLabel: label,
              onPressed: toggle,
            ),
          ),
        ),
      );
    }
    return Tappable(
      label: label,
      selected: fav,
      onTap: toggle,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 10, offset: Offset(0, 2))],
            ),
            child: Icon(
              fav ? AppIcons.heart_fill : AppIcons.heart,
              size: size * 0.52,
              color: fav ? AppColors.heart : AppColors.label,
            ),
          ),
        ),
      ),
    );
  }
}

class AwardBadge extends StatelessWidget {
  const AwardBadge(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(AppIcons.rosette, size: 13, color: AppColors.onAccent),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.onAccent)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────── place cards

/// Photo card for horizontal carousels.
class PlaceCard extends StatelessWidget {
  const PlaceCard({super.key, required this.place, this.width = 220, this.imageHeight = 165, this.badge});

  final Place place;
  final double width;
  final double imageHeight;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final photos = place.photos;
    final b = badge;
    return SizedBox(
      width: width,
      child: Tappable(
        label: trf('{0}، {1}، {2}، ', [(place.name), (place.typeLabel), (place.area)])
            '${place.reviewCount == 0 ? 'جديد' : 'التقييم ${place.rating.toStringAsFixed(1)}'}',
        onTap: () => context.push('/place/${place.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: imageHeight,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: PlaceImage(url: photos.isEmpty ? null : photos.first, fallback: place.color, radius: 14),
                  ),
                  PositionedDirectional(top: 2, end: 2, child: HeartButton(place: place)),
                  if (b != null) PositionedDirectional(start: 10, bottom: 10, child: AwardBadge(b)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(place.name, style: Txt.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            RatingRow(value: place.rating, count: place.reviewCount),
            const SizedBox(height: 2),
            Text(
              '${place.typeLabel} · ${place.area}',
              style: Txt.footnote,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            OpenStatusText(place),
          ],
        ),
      ),
    );
  }
}

/// Horizontal carousel of [PlaceCard]s.
class PlaceCarousel extends StatelessWidget {
  const PlaceCarousel({super.key, required this.places, this.cardWidth = 220, this.imageHeight = 165, this.badge});

  final List<Place> places;
  final double cardWidth;
  final double imageHeight;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: imageHeight + 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
        itemCount: places.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (_, i) => PlaceCard(place: places[i], width: cardWidth, imageHeight: imageHeight, badge: badge),
      ),
    );
  }
}

/// List row with a square photo (search results, rankings).
class PlaceRow extends StatelessWidget {
  const PlaceRow({
    super.key,
    required this.place,
    this.rank,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: Gap.pad, vertical: 8),
  });

  final Place place;
  final int? rank;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final photos = place.photos;
    final r = rank;
    return Tappable(
      label: trf('{0}{1}، {2}، {3}', [(r == null ? '' : trf('رقم {0}، ', [r])), (place.name), (place.typeLabel), (place.area)]),
      onTap: onTap ?? () => context.push('/place/${place.id}'),
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            if (r != null)
              SizedBox(
                width: 28,
                child: Text('$r', textAlign: TextAlign.center, style: Txt.title3.copyWith(color: AppColors.secondary)),
              ),
            if (r != null) const SizedBox(width: 6),
            PlaceImage(url: photos.isEmpty ? null : photos.first, fallback: place.color, width: 86, height: 86, radius: 12),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(place.name, style: Txt.headline, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  RatingRow(value: place.rating, count: place.reviewCount),
                  const SizedBox(height: 3),
                  Text(
                    place.pricePerPerson == null
                        ? '${place.typeLabel} · ${place.area}'
                        : '${place.typeLabel} · ${place.area} · ${spendLabel(place.pricePerPerson!)}',
                    style: Txt.footnote,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  OpenStatusText(place),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color openStatusColor(OpenState s) => switch (s) {
      OpenState.open => AppColors.accentInk,
      OpenState.closingSoon => AppColors.amberInk,
      OpenState.closed => AppColors.danger,
      OpenState.unknown => AppColors.secondary,
    };

/// "مفتوح · يسد 12 بالليل" (green), "يسد بعد 40 دقيقة" (amber), "سادّ · يفتح…" (red).
/// The words carry the meaning; colour only repeats it.
class OpenStatusText extends StatelessWidget {
  const OpenStatusText(this.place, {super.key, this.size = 13});
  final Place place;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = openStatus(place.hours, DateTime.now());
    if (s.state == OpenState.unknown) return const SizedBox.shrink();
    return Text(
      s.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: openStatusColor(s.state)),
    );
  }
}

/// Services a place offers, as icon + label chips.
class AmenityChips extends StatelessWidget {
  const AmenityChips(this.place, {super.key});
  final Place place;

  @override
  Widget build(BuildContext context) {
    final order = Amenity.values.where(place.amenities.contains);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final a in order)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(color: AppColors.fill, borderRadius: BorderRadius.circular(10)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(a.icon, size: 15, color: AppColors.label),
                const SizedBox(width: 6),
                Text(
                  a == Amenity.wifi && place.wifiMbps != null ? trf('واي فاي {0} ميگا', [(place.wifiMbps)]) : a.label,
                  style: const TextStyle(fontSize: 14),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────── layout

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.subtitle, this.action, this.onAction});

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final s = subtitle;
    final a = action;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (s != null) Text(s, style: Txt.footnote),
                Text(title, style: Txt.title2),
              ],
            ),
          ),
          if (a != null)
            Tappable(
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  a,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The iOS 26 top edge: no bar background, the content fades softly under the
/// status bar and the title (UIKit draws the blur). Nothing before iOS 26.
class _TopEdge extends StatelessWidget {
  const _TopEdge({required this.controller, required this.height, required this.background});
  final ScrollController controller;
  final double height;
  final Color background;

  @override
  Widget build(BuildContext context) => CNScrollEdgeEffect(
        edge: CNScrollEdge.top,
        height: height,
        controller: controller,
        backgroundColor: background,
      );
}

/// Tab root with an iOS large title that collapses while scrolling.
/// On iOS 26+ the bar is clear and the content fades under it, as in Apple's apps.
class LargeTitlePage extends StatefulWidget {
  const LargeTitlePage({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.onRefresh,
    this.background,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final Future<void> Function()? onRefresh;
  final Color? background;

  @override
  State<LargeTitlePage> createState() => _LargeTitlePageState();
}

class _LargeTitlePageState extends State<LargeTitlePage> {
  final _scroll = ScrollController();

  /// The large title has scrolled away: show the small one in the top bar.
  final _collapsed = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      final c = _scroll.hasClients && _scroll.offset > 40;
      if (c != _collapsed.value) _collapsed.value = c;
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _collapsed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final refresh = widget.onRefresh;
    final background = widget.background ?? AppColors.bg;
    final glass = nativeGlass;
    final top = MediaQuery.paddingOf(context).top;
    // CupertinoPageScaffold scrolls to the top when the status bar is tapped,
    // through the primary scroll controller.
    return PrimaryScrollController(
      controller: _scroll,
      child: CupertinoPageScaffold(
        backgroundColor: background,
        child: Stack(
          children: [
            CustomScrollView(
              controller: _scroll,
              slivers: [
                CupertinoSliverNavigationBar(
                  largeTitle: Text(widget.title),
                  // iOS 26: the small title and the buttons sit above the edge blur (below).
                  middle: glass ? const SizedBox.shrink() : null,
                  trailing: glass ? null : widget.trailing,
                  transitionBetweenRoutes: false,
                  backgroundColor: glass ? background.withValues(alpha: 0) : background.withValues(alpha: 0.94),
                  border: glass ? null : Border(bottom: BorderSide(color: AppColors.barLine, width: 0.0)),
                ),
                if (refresh != null) CupertinoSliverRefreshControl(onRefresh: refresh),
                SliverPadding(
                  padding: EdgeInsets.only(bottom: 32 + MediaQuery.paddingOf(context).bottom),
                  sliver: SliverList(delegate: SliverChildListDelegate(widget.children)),
                ),
              ],
            ),
            if (glass) ...[
              _TopEdge(controller: _scroll, height: top + 44, background: background),
              Positioned(
                top: top,
                left: 0,
                right: 0,
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: NavigationToolbar(
                    middle: ValueListenableBuilder<bool>(
                      valueListenable: _collapsed,
                      builder: (_, collapsed, __) => AnimatedOpacity(
                        opacity: collapsed ? 1 : 0,
                        duration: const Duration(milliseconds: 150),
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.label),
                        ),
                      ),
                    ),
                    trailing: widget.trailing,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A page pushed inside a tab (حسابي ← محفظة النقاط ...): inline title, a glass
/// back button, the tab bar still visible, content fading under the top edge.
class InlinePage extends StatefulWidget {
  const InlinePage({
    super.key,
    required this.title,
    required this.children,
    this.previousTitle,
    this.trailing,
    this.onRefresh,
    this.background,
  });

  final String title;
  final List<Widget> children;

  /// The page the back button returns to, read out by VoiceOver.
  final String? previousTitle;
  final Widget? trailing;
  final Future<void> Function()? onRefresh;
  final Color? background;

  @override
  State<InlinePage> createState() => _InlinePageState();
}

class _InlinePageState extends State<InlinePage> {
  final _scroll = ScrollController();
  static const _bar = 52.0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final refresh = widget.onRefresh;
    final background = widget.background ?? AppColors.grouped;
    final glass = nativeGlass;
    final top = MediaQuery.paddingOf(context).top;
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final trailing = widget.trailing;
    return PrimaryScrollController(
      controller: _scroll,
      child: CupertinoPageScaffold(
        backgroundColor: background,
        child: Stack(
          children: [
            CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverToBoxAdapter(child: SizedBox(height: top + _bar)),
                if (refresh != null) CupertinoSliverRefreshControl(onRefresh: refresh),
                SliverPadding(
                  padding: EdgeInsets.only(top: 4, bottom: 32 + MediaQuery.paddingOf(context).bottom),
                  sliver: SliverList(delegate: SliverChildListDelegate(widget.children)),
                ),
              ],
            ),
            if (glass)
              _TopEdge(controller: _scroll, height: top + _bar, background: background)
            else
              // Before iOS 26: the classic translucent bar behind the title.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: top + _bar,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: background.withValues(alpha: 0.85),
                        border: Border(bottom: BorderSide(color: AppColors.barLine, width: 0.0)),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              top: top,
              left: 0,
              right: 0,
              height: _bar,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: NavigationToolbar(
                  leading: canPop ? GlassBackButton(to: widget.previousTitle) : null,
                  middle: Semantics(
                    header: true,
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.label),
                    ),
                  ),
                  trailing: trailing,
                  middleSpacing: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Filter pill: outlined, black when selected. 44pt tall hit area.
class PillChip extends StatelessWidget {
  const PillChip({super.key, required this.label, required this.active, required this.onTap, this.icon});

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final fg = active ? AppColors.onLabel : AppColors.label;
    final i = icon;
    return Tappable(
      selected: active,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: active ? AppColors.label : AppColors.bg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: active ? AppColors.label : AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (i != null) ...[Icon(i, size: 17, color: fg), const SizedBox(width: 6)],
              Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

class ChipsRow extends StatelessWidget {
  const ChipsRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Gap.pad),
        itemCount: children.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => children[i],
      ),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key, this.icon});
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final i = icon;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.pad, vertical: 12),
      child: Row(
        children: [
          if (i != null) ...[Icon(i, size: 20, color: AppColors.secondary), const SizedBox(width: 10)],
          Expanded(child: Text(text, style: Txt.secondary)),
        ],
      ),
    );
  }
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.pad, vertical: 32),
      child: Column(
        children: [
          Icon(AppIcons.wifi, size: 36, color: AppColors.secondary),
          const SizedBox(height: 10),
          Text(message, style: Txt.secondary, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          OutlinedButton(onPressed: onRetry, child: const Text(tr('جرّب مرة ثانية'))),
        ],
      ),
    );
  }
}

/// Card shown on personal tabs when nobody is signed in.
class SignInPrompt extends StatelessWidget {
  const SignInPrompt({super.key, required this.title, required this.message});
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Gap.pad),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.accent,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: AppColors.accent.withValues(alpha: 0.25), blurRadius: 22, offset: const Offset(0, 10))],
      ),
      child: Stack(
        children: [
          const Positioned.fill(child: BrandPattern(color: Colors.white, opacity: 0.15)),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const YallaMark(size: 44, trail: Colors.white),
                const SizedBox(height: 12),
                Text(title, style: Txt.title1.copyWith(color: Colors.white)),
                const SizedBox(height: 4),
                Text(message, style: const TextStyle(fontSize: 15, height: 1.4, color: Color(0xD9FFFFFF))),
                const SizedBox(height: 18),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.accent),
                  onPressed: () => context.push('/auth'),
                  child: const Text(tr('سجّل دخول أو سوّي حساب')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.size = 36});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.accentTint),
      child: Text(
        name.isEmpty ? tr('؟') : name.characters.first,
        style: TextStyle(fontSize: size * 0.42, fontWeight: FontWeight.w700, color: AppColors.accentInk),
      ),
    );
  }
}

/// "زيارة مؤكدة": the reviewer booked here through the app or redeemed an offer.
class VerifiedBadge extends StatelessWidget {
  const VerifiedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: AppColors.accentTint, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.checkmark_seal_fill, size: 13, color: AppColors.accentInk),
          const SizedBox(width: 4),
          Text(tr('زيارة مؤكدة'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accentInk)),
        ],
      ),
    );
  }
}

/// Booking status as a coloured pill; the text is always there, colour is a second cue.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});
  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      BookingStatus.pending => (AppColors.amberTint, AppColors.amberInk),
      BookingStatus.confirmed => (AppColors.accentTint, AppColors.accentInk),
      BookingStatus.cancelled => (AppColors.fill, AppColors.secondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(status.label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

/// The SF Symbol each tile icon stands for: on an iPhone the tiles draw Apple's own glyphs.
final Map<IconData, String> _sfNames = {
  AppIcons.bell_fill: 'bell.fill',
  AppIcons.building_2_fill: 'building.2.fill',
  AppIcons.person_badge_plus_fill: 'person.badge.plus.fill',
  AppIcons.chart_bar_alt_fill: 'chart.bar.fill',
  AppIcons.gear_solid: 'gearshape.fill',
  AppIcons.gift_fill: 'gift.fill',
  AppIcons.person_2_fill: 'person.2.fill',
  AppIcons.question_circle_fill: 'questionmark.circle.fill',
  AppIcons.star_circle_fill: 'star.circle.fill',
  AppIcons.star_fill: 'star.fill',
  AppIcons.ticket_fill: 'ticket.fill',
};

/// iOS Settings-style coloured squircle with a white symbol, for list tiles.
class TileIcon extends StatelessWidget {
  const TileIcon(this.icon, this.color, {super.key});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sf = _sfNames[icon];
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: color,
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(7.5)),
      ),
      child: sf != null && nativeSymbols
          ? CNIcon(symbol: CNSymbol(sf, size: 17, color: Colors.white))
          : Icon(icon, size: 18, color: Colors.white),
    );
  }
}

/// A round Liquid Glass button for a navigation bar (back, add, edit…):
/// UIKit's own on iOS 26+, a quiet filled circle elsewhere.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.symbol,
    required this.fallback,
    required this.label,
    required this.onPressed,
  });

  final String symbol;
  final IconData fallback;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (nativeGlass) {
      return SizedBox(
        width: 44,
        height: 44,
        child: CNButton.icon(
          icon: CNSymbol(symbol, size: 17, weight: CNSymbolWeight.semibold, color: AppColors.label),
          config: const CNButtonConfig(style: CNButtonStyle.glass),
          semanticLabel: label,
          onPressed: onPressed,
        ),
      );
    }
    return Tappable(
      label: label,
      onTap: onPressed,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.surface.withValues(alpha: 0.9),
          boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 10, offset: Offset(0, 2))],
        ),
        child: Icon(fallback, size: 20, color: AppColors.label),
      ),
    );
  }
}

/// An on/off switch: UIKit's own on the iPhone, Cupertino's elsewhere.
class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, required this.onChanged, this.label});
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final change = onChanged;
    if (nativeControls) {
      return CNSwitch(
        value: value,
        enabled: change != null,
        color: AppColors.accentInk,
        semanticLabel: label,
        onChanged: change ?? (_) {},
      );
    }
    return CupertinoSwitch(value: value, activeTrackColor: AppColors.accentInk, onChanged: change);
  }
}

/// A segmented control: UIKit's own on the iPhone, Cupertino's elsewhere.
class AppSegmented extends StatelessWidget {
  const AppSegmented({super.key, required this.labels, required this.index, required this.onChanged, this.label});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    if (nativeControls) {
      return CNSegmentedControl(labels: labels, selectedIndex: index, semanticLabel: label, onValueChanged: onChanged);
    }
    return CupertinoSlidingSegmentedControl<int>(
      groupValue: index,
      onValueChanged: (i) {
        if (i != null) onChanged(i);
      },
      children: {
        for (var i = 0; i < labels.length; i++)
          i: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(labels[i], style: const TextStyle(fontSize: 15)),
          ),
      },
    );
  }
}

/// The back button of a pushed page: a glass circle with a chevron, as on iOS 26.
class GlassBackButton extends StatelessWidget {
  const GlassBackButton({super.key, this.to});

  /// The page it returns to, for VoiceOver.
  final String? to;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return GlassIconButton(
      symbol: rtl ? 'chevron.right' : 'chevron.left',
      fallback: rtl ? AppIcons.chevron_right : AppIcons.chevron_left,
      label: to == null ? tr('رجوع') : trf('رجوع إلى {0}', [to]),
      onPressed: () => Navigator.maybePop(context),
    );
  }
}

/// The brand mark: a dotted path from home (the ring) to the place (the pin).
class YallaMark extends StatelessWidget {
  const YallaMark({super.key, this.size = 32, this.pin = AppColors.rose, this.trail});

  final double size;
  final Color pin;
  final Color? trail;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        heightFactor: 1,
        child: CustomPaint(size: Size.square(size), painter: _MarkPainter(pin, trail ?? AppColors.accentInk)),
      );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.pin, this.trail);
  final Color pin;
  final Color trail;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100;
    Offset o(double x, double y) => Offset(x * s, y * s);

    // The path: round dots every 8 units along a gentle S from home to the pin.
    final path = Path()
      ..moveTo(16 * s, 86 * s)
      ..cubicTo(34 * s, 86 * s, 30 * s, 64 * s, 48 * s, 62 * s)
      ..cubicTo(66 * s, 60 * s, 70 * s, 54 * s, 66 * s, 42 * s);
    final dot = Paint()..color = trail;
    for (final metric in path.computeMetrics()) {
      for (var d = 8 * s; d < metric.length - 2 * s; d += 8 * s) {
        final t = metric.getTangentForOffset(d);
        if (t != null) canvas.drawCircle(t.position, 2.3 * s, dot);
      }
    }

    // Home: an open ring where the path starts.
    canvas.drawCircle(
      o(16, 86),
      5 * s,
      Paint()
        ..color = trail
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6 * s,
    );

    // The place: a pin with its hole cut out.
    final body = Path()
      ..moveTo(66 * s, 4 * s)
      ..cubicTo(56.6 * s, 4 * s, 49 * s, 11.3 * s, 49 * s, 20.3 * s)
      ..cubicTo(49 * s, 30.9 * s, 60.4 * s, 39 * s, 64.6 * s, 42.7 * s)
      ..quadraticBezierTo(66 * s, 43.8 * s, 67.4 * s, 42.7 * s)
      ..cubicTo(71.6 * s, 39 * s, 83 * s, 30.9 * s, 83 * s, 20.3 * s)
      ..cubicTo(83 * s, 11.3 * s, 75.4 * s, 4 * s, 66 * s, 4 * s)
      ..close();
    final hole = Path()..addOval(Rect.fromCircle(center: o(66, 20), radius: 6.2 * s));
    canvas.drawPath(Path.combine(PathOperation.difference, body, hole), Paint()..color = pin);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.pin != pin || old.trail != trail;
}

/// The brand's dotted path drawn big and soft behind a hero card, with a couple
/// of sparkles, like the teaser posts. Purely decorative: ignores taps and is
/// hidden from screen readers. Put it first in a Stack, under the card's content.
class BrandPattern extends StatelessWidget {
  const BrandPattern({super.key, required this.color, this.opacity = 0.22, this.flip = false});

  final Color color;
  final double opacity;
  final bool flip;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ExcludeSemantics(
          child: CustomPaint(painter: _PatternPainter(color, opacity, flip), size: Size.infinite),
        ),
      );
}

class _PatternPainter extends CustomPainter {
  const _PatternPainter(this.color, this.opacity, this.flip);
  final Color color;
  final double opacity;
  final bool flip;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    canvas.save();
    if (flip) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    final soft = Paint()..color = color.withValues(alpha: opacity);
    final path = Path()
      ..moveTo(-0.05 * w, 0.95 * h)
      ..cubicTo(0.28 * w, 0.98 * h, 0.22 * w, 0.62 * h, 0.5 * w, 0.6 * h)
      ..cubicTo(0.78 * w, 0.58 * h, 0.95 * w, 0.3 * h, 1.05 * w, 0.02 * h);
    for (final metric in path.computeMetrics()) {
      for (var d = 18.0; d < metric.length; d += 22) {
        final t = metric.getTangentForOffset(d);
        if (t != null) canvas.drawCircle(t.position, 3.6, soft);
      }
    }
    canvas.drawCircle(
      Offset(0.1 * w, 0.92 * h),
      11,
      Paint()
        ..color = color.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    final spark = Paint()..color = color.withValues(alpha: (opacity * 2.4).clamp(0, 1));
    void star(Offset c, double r) {
      final s = Path()
        ..moveTo(c.dx, c.dy - r)
        ..quadraticBezierTo(c.dx + r * 0.14, c.dy - r * 0.14, c.dx + r, c.dy)
        ..quadraticBezierTo(c.dx + r * 0.14, c.dy + r * 0.14, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx - r * 0.14, c.dy + r * 0.14, c.dx - r, c.dy)
        ..quadraticBezierTo(c.dx - r * 0.14, c.dy - r * 0.14, c.dx, c.dy - r)
        ..close();
      canvas.drawPath(s, spark);
    }

    star(Offset(0.86 * w, 0.2 * h), 11);
    star(Offset(0.74 * w, 0.1 * h), 5.5);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PatternPainter old) => old.color != color || old.opacity != opacity || old.flip != flip;
}
