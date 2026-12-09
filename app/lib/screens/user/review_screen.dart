import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/models/models.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/widgets/yalla_sheets.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  Future<List<Review>>? _mine;
  bool? _wasSignedIn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = context.watch<AppState>().signedIn;
    if (_wasSignedIn != signedIn) {
      _wasSignedIn = signedIn;
      _mine = signedIn ? repoOf(context).myReviews() : Future.value(const <Review>[]);
    }
  }

  Future<void> _write() async {
    final pts = await showReviewSheet(context);
    if (pts == null || !mounted) return;
    setState(() => _mine = repoOf(context).myReviews());
    toast(context, 'شكراً! ربحت $pts نقطة 🎉');
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.pad, 40, Gap.pad, 120),
        children: [
          const Text('قيّم', style: Txt.xl),
          const SizedBox(height: 16),
          const Text('شاركنا تجربتك', style: Txt.h3),
          const SizedBox(height: 16),
          _BigButton(icon: Icons.edit_outlined, label: 'اكتب تقييم', white: true, onTap: _write),
          const SizedBox(height: 12),
          _BigButton(icon: Icons.add_photo_alternate_outlined, label: 'ارفع صورة أو فيديو', onTap: _write),
          const SizedBox(height: 16),
          FutureBuilder<List<Review>>(
            future: _mine,
            builder: (context, snap) {
              final mine = snap.data ?? const <Review>[];
              final progress = monthlyProgress(mine, DateTime.now()).clamp(0, monthlyGoal);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(Gap.radius),
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: SectionTitle(
                            'إنجازاتك',
                            action: TextButton(onPressed: () => context.go('/account'), child: const Text('عرض الكل')),
                          ),
                        ),
                        for (final a in achievements(mine)) ...[
                          const Divider(height: 1),
                          _AchievementRow(a: a),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    constraints: const BoxConstraints(minHeight: 180),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Gap.radius),
                      gradient: const LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: [Color(0xFF4F97A8), Color(0xFF2B5E6B)],
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 90),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: progress / monthlyGoal,
                            minHeight: 6,
                            backgroundColor: Colors.black26,
                            color: AppColors.accent,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text('قيّم $monthlyGoal أماكن هالشهر ($progress/$monthlyGoal)', style: Txt.strong),
                        const Text('واربح خصم 15% بأماكن مختارة', style: TextStyle(fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.icon, required this.label, required this.onTap, this.white = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool white;

  @override
  Widget build(BuildContext context) {
    final fg = white ? Colors.black : Colors.white;
    return Material(
      color: white ? Colors.white : AppColors.accentDeep,
      shape: StadiumBorder(side: white ? BorderSide.none : const BorderSide(color: AppColors.accent)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 54,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: fg, size: 20),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(color: fg, fontSize: 16, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _AchievementRow extends StatelessWidget {
  const _AchievementRow({required this.a});
  final Achievement a;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(shape: BoxShape.circle, color: a.done ? AppColors.accent : Colors.white),
            child: Icon(a.done ? Icons.check : Icons.lock_outline, color: Colors.black, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text(a.sub, style: Txt.small),
              ],
            ),
          ),
          Text('+${a.points}', style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w700, fontSize: 13)),
        ],
      ),
    );
  }
}
