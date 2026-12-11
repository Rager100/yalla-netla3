import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';

// ─────────────────────────────────────────────────────────────── helpers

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
      cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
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
    return Tappable(
      label: 'إغلاق',
      onTap: onTap,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: AppColors.fill, shape: BoxShape.circle),
            child: Icon(CupertinoIcons.xmark, size: 15, color: AppColors.secondary),
          ),
        ),
      ),
    );
  }
}

/// White round button floating over photos or the map.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.label, required this.onTap, this.color, this.size = 38});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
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
                    Icon(CupertinoIcons.star_fill, size: size, color: AppColors.starEmpty),
                    ClipRect(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: (value - i).clamp(0.0, 1.0),
                        child: Icon(CupertinoIcons.star_fill, size: size, color: AppColors.star),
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
    return Semantics(
      label: 'التقييم ${value.toStringAsFixed(1)} من 5${n == null ? '' : '، ${formatCount(n)} تقييم'}',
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
  const HeartButton({super.key, required this.place, this.size = 34});

  final Place place;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fav = context.watch<AppState>().favorites.contains(place.id);
    return Tappable(
      label: fav ? 'شيل ${place.name} من المحفوظات' : 'احفظ ${place.name}',
      selected: fav,
      onTap: () async {
        HapticFeedback.lightImpact();
        if (!await requireSignIn(context) || !context.mounted) return;
        try {
          await context.read<AppState>().toggleFavorite(place.id);
        } catch (e) {
          if (context.mounted) toastError(context, e);
        }
      },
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
              fav ? CupertinoIcons.heart_fill : CupertinoIcons.heart,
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
          const Icon(CupertinoIcons.rosette, size: 13, color: Colors.black),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.black)),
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
        label: '${place.name}، ${place.typeLabel}، ${place.area}، التقييم ${place.rating.toStringAsFixed(1)}',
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
      label: '${r == null ? '' : 'رقم $r، '}${place.name}، ${place.typeLabel}، ${place.area}',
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
                  a == Amenity.wifi && place.wifiMbps != null ? 'واي فاي ${place.wifiMbps} ميگا' : a.label,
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

/// Tab root with an iOS large title that collapses while scrolling.
class LargeTitlePage extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final refresh = onRefresh;
    final background = this.background ?? AppColors.bg;
    // CupertinoPageScaffold lets the bar stay invisible until content scrolls
    // under it (as on iOS) and scrolls to the top when the status bar is tapped.
    return CupertinoPageScaffold(
      backgroundColor: background,
      child: CustomScrollView(
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: Text(title),
            trailing: trailing,
            transitionBetweenRoutes: false,
            backgroundColor: background.withValues(alpha: 0.94),
            border: Border(bottom: BorderSide(color: AppColors.barLine, width: 0.0)),
          ),
          if (refresh != null) CupertinoSliverRefreshControl(onRefresh: refresh),
          SliverPadding(
            padding: EdgeInsets.only(bottom: 32 + MediaQuery.paddingOf(context).bottom),
            sliver: SliverList(delegate: SliverChildListDelegate(children)),
          ),
        ],
      ),
    );
  }
}

/// A page pushed inside a tab (حسابي ← محفظة النقاط ...): inline title, a back
/// button named after the page it returns to, the tab bar still visible.
class InlinePage extends StatelessWidget {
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
  final String? previousTitle;
  final Widget? trailing;
  final Future<void> Function()? onRefresh;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final refresh = onRefresh;
    final background = this.background ?? AppColors.grouped;
    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: CupertinoNavigationBar(
        middle: Text(title),
        previousPageTitle: previousTitle,
        trailing: trailing,
        transitionBetweenRoutes: false,
        backgroundColor: background.withValues(alpha: 0.94),
        border: Border(bottom: BorderSide(color: AppColors.barLine, width: 0.0)),
      ),
      child: CustomScrollView(
        slivers: [
          if (refresh != null) CupertinoSliverRefreshControl(onRefresh: refresh),
          SliverSafeArea(
            bottom: false,
            sliver: SliverPadding(
              padding: EdgeInsets.only(top: 8, bottom: 32 + MediaQuery.paddingOf(context).bottom),
              sliver: SliverList(delegate: SliverChildListDelegate(children)),
            ),
          ),
        ],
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
          Icon(CupertinoIcons.wifi, size: 36, color: AppColors.secondary),
          const SizedBox(height: 10),
          Text(message, style: Txt.secondary, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          OutlinedButton(onPressed: onRetry, child: const Text('جرّب مرة ثانية')),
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.accentTint, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const YallaMark(size: 40),
          const SizedBox(height: 12),
          Text(title, style: Txt.title3),
          const SizedBox(height: 4),
          Text(message, style: Txt.secondary),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => context.push('/auth'), child: const Text('سجّل دخول أو سوّي حساب')),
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
        name.isEmpty ? '؟' : name.characters.first,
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
          Icon(CupertinoIcons.checkmark_seal_fill, size: 13, color: AppColors.accentInk),
          const SizedBox(width: 4),
          Text('زيارة مؤكدة', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.accentInk)),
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

/// iOS Settings-style coloured icon square for list tiles.
class TileIcon extends StatelessWidget {
  const TileIcon(this.icon, this.color, {super.key});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(7)),
      child: Icon(icon, size: 18, color: Colors.white),
    );
  }
}

/// The brand mark: a pin with an outward arrow ("نطلع").
class YallaMark extends StatelessWidget {
  const YallaMark({super.key, this.size = 32, this.pin = AppColors.accent, this.arrow});

  final double size;
  final Color pin;
  final Color? arrow;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        heightFactor: 1,
        child: CustomPaint(size: Size.square(size), painter: _MarkPainter(pin, arrow ?? AppColors.label)),
      );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.pin, this.arrow);
  final Color pin;
  final Color arrow;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 64;
    final path = Path()
      ..moveTo(32 * s, 4 * s)
      ..cubicTo(19.3 * s, 4 * s, 9 * s, 14.1 * s, 9 * s, 26.6 * s)
      ..cubicTo(9 * s, 43.5 * s, 32 * s, 60 * s, 32 * s, 60 * s)
      ..cubicTo(32 * s, 60 * s, 55 * s, 43.5 * s, 55 * s, 26.6 * s)
      ..cubicTo(55 * s, 14.1 * s, 44.7 * s, 4 * s, 32 * s, 4 * s)
      ..close();
    canvas.drawPath(path, Paint()..color = pin);
    final stroke = Paint()
      ..color = arrow
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawLine(Offset(25.5 * s, 33.5 * s), Offset(39 * s, 20 * s), stroke);
    canvas.drawPath(
      Path()
        ..moveTo(30 * s, 20 * s)
        ..lineTo(39 * s, 20 * s)
        ..lineTo(39 * s, 29 * s),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate) => oldDelegate.pin != pin || oldDelegate.arrow != arrow;
}
