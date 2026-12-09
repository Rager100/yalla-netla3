import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message, textAlign: TextAlign.center)));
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

/// Standard modal bottom sheet that moves above the keyboard.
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
            Text(title, style: Txt.h3),
            const SizedBox(height: 16),
            builder(ctx),
          ],
        ),
      ),
    ),
  );
}

/// Coloured block standing in for a photo until real images exist.
class PlacePhoto extends StatelessWidget {
  const PlacePhoto({super.key, required this.place, this.height, this.radius = Gap.radius, this.iconSize = 40, this.children = const []});

  final Place place;
  final double? height;
  final double radius;
  final double iconSize;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: place.color),
            if (place.coverUrl != null)
              Image.network(place.coverUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())
            else
              Center(child: Icon(Icons.image_outlined, size: iconSize, color: Colors.white70)),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.center,
                  colors: [Color(0x59000000), Colors.transparent],
                ),
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Five green dots, partially filled for fractional ratings (fills from the reading start).
class RatingDots extends StatelessWidget {
  const RatingDots({super.key, required this.value, this.size = 12});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${value.toStringAsFixed(1)} من 5',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 5; i++)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 2),
              child: SizedBox(
                width: size,
                height: size,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipOval(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: FractionallySizedBox(
                          widthFactor: (value - i).clamp(0, 1).toDouble(),
                          heightFactor: 1,
                          child: const ColoredBox(color: AppColors.accent),
                        ),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.accent, width: 1.5)),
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

class PillChip extends StatelessWidget {
  const PillChip({super.key, required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      child: Material(
        color: active ? Colors.white : AppColors.accentDeep,
        shape: StadiumBorder(side: BorderSide(color: active ? Colors.white : AppColors.accentLine)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: active ? Colors.black : Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

class ChipsRow extends StatelessWidget {
  const ChipsRow({super.key, required this.children, this.padding = Gap.pad});

  final List<Widget> children;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: padding),
        itemCount: children.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => children[i],
      ),
    );
  }
}

/// Square colour thumbnail used in list rows.
class PlaceThumb extends StatelessWidget {
  const PlaceThumb({super.key, required this.color, this.size = 64});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Container(width: size, height: size, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(10)));
}

class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.leading, required this.title, this.subtitle, this.extra, this.trailing, this.onTap});

  final Widget leading;
  final String title;
  final String? subtitle;
  final String? extra;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Txt.strong),
                  if (subtitle != null) Text(subtitle!, style: Txt.smallSoft),
                  if (extra != null) Text(extra!, style: Txt.small),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(text, style: Txt.h3)),
        if (action != null) action!,
      ],
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(text, style: Txt.small),
      );
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Text(message, style: Txt.small, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('جرّب مرة ثانية')),
        ],
      ),
    );
  }
}

/// Prompt shown on personal tabs when nobody is signed in.
class SignInPrompt extends StatelessWidget {
  const SignInPrompt({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(Gap.radius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(message, style: Txt.body),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => context.push('/auth'), child: const Text('سجّل دخول')),
        ],
      ),
    );
  }
}

/// Round 1–5 picker used for writing a review.
class DotRatingPicker extends StatelessWidget {
  const DotRatingPicker({super.key, required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var n = 1; n <= 5; n++)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Semantics(
              button: true,
              selected: value == n,
              label: '$n من 5',
              child: InkResponse(
                onTap: () => onChanged(n),
                radius: 24,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: n <= value ? AppColors.accent : Colors.transparent,
                    border: Border.all(color: AppColors.accent, width: 2),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.size = 32, this.filled = false});

  final String name;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: filled ? AppColors.accent : AppColors.border),
      child: Text(
        name.isEmpty ? '؟' : name.characters.first,
        style: TextStyle(
          fontSize: size * 0.4,
          fontWeight: FontWeight.w700,
          color: filled ? Colors.black : AppColors.accent,
        ),
      ),
    );
  }
}

/// Star + number (+ optional count). Meaning never depends on colour alone.
class RatingLabel extends StatelessWidget {
  const RatingLabel({super.key, required this.value, this.count});

  final double value;
  final String? count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'التقييم ${value.toStringAsFixed(1)} من 5${count == null ? '' : '، $count تقييم'}',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 16, color: AppColors.gold),
          const SizedBox(width: 3),
          Text(value.toStringAsFixed(1), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          if (count != null) ...[
            const SizedBox(width: 4),
            Text('($count)', style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
          ],
        ],
      ),
    );
  }
}
