import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:yalla_netla3/l10n/tr.dart';
import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/glass_surface.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

/// Share my code, and, for a new account, enter the code of the friend who invited me.
Future<void> showInviteSheet(BuildContext context) async {
  if (!await requireSignIn(context) || !context.mounted) return;
  await showAppSheet<void>(context,
      title: isEn ? 'Invite Friends' : 'اعزم ربعك', builder: (_) => const _InviteForm());
}

class _InviteForm extends StatefulWidget {
  const _InviteForm();
  @override
  State<_InviteForm> createState() => _InviteFormState();
}

class _InviteFormState extends State<_InviteForm> {
  final _code = TextEditingController();
  late Future<({int joined, int rewarded, bool canEnter})> _status = repoOf(context).inviteStatus();
  bool _busy = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _share(String code) {
    final box = context.findRenderObject() as RenderBox;
    SharePlus.instance.share(ShareParams(
        text: isEn
            ? 'Join me on Outly, the app for places in Baghdad. After you sign up, open Rewards, then Invite friends, and enter my code: $code'
            : 'تعال ويايه على Outly، تطبيق أماكن بغداد. من تسوي حساب، افتح المكافآت، بعدين «اعزم ربعك»، واكتب كودي: $code',
        sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size));
  }

  Future<void> _use() async {
    if (_busy || _code.text.trim().length != 6) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repoOf(context).useInvite(_code.text);
      HapticFeedback.mediumImpact();
      if (mounted) setState(() => _done = true);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = context.watch<AppState>().profile?.friendCode;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(
          isEn
              ? 'Send your code to a friend. When they join and earn their first points, you get ${Points.invite} points. Up to 10 friends a month.'
              : 'دزّ كودك لصديقك. من يسجّل ويجمع أول نقاطه، تاخذ إنت ${Points.invite} نقطة. لحد 10 أصدقاء بالشهر.',
          style: Txt.secondary),
      if (mine != null) ...[
        const SizedBox(height: 14),
        Tappable(
            label: isEn ? 'Copy my code $mine' : 'انسخ كودي $mine',
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: mine));
              HapticFeedback.lightImpact();
              if (context.mounted) toast(context, isEn ? 'Code copied' : 'انتسخ الكود');
            },
            child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: glassBox(radius: 16, color: AppColors.glassTile, lifted: false),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(mine,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: 6, color: AppColors.label)),
              const SizedBox(width: 12),
              Icon(AppIcons.doc_on_doc, size: 20, color: AppColors.accentInk),
              const SizedBox(width: 5),
              Text(isEn ? 'Copy' : 'انسخ',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.accentInk)),
            ]))),
        const SizedBox(height: 12),
        FilledButton.icon(
            onPressed: () => _share(mine),
            icon: const Icon(AppIcons.user_plus, size: 20),
            label: Text(isEn ? 'Share my code' : 'دزّ الكود')),
      ],
      FutureBuilder(
          future: _status,
          builder: (context, snap) {
            if (snap.hasError) {
              return ErrorRetry(
                  message: friendlyError(snap.error!),
                  onRetry: () => setState(() => _status = repoOf(context).inviteStatus()));
            }
            final s = snap.data;
            if (s == null) {
              return const Padding(padding: EdgeInsets.all(16), child: CupertinoActivityIndicator());
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (s.joined > 0) ...[
                const SizedBox(height: 14),
                Text(
                    isEn
                        ? 'Joined with your code: ${s.joined} · Points earned: ${s.rewarded * Points.invite}'
                        : 'سجّلوا بكودك: ${s.joined} · نقاطك منهم: ${s.rewarded * Points.invite}',
                    textAlign: TextAlign.center,
                    style: Txt.footnote),
              ],
              if (_done) ...[
                const SizedBox(height: 18),
                Text(isEn ? 'Done. Your friend’s invite is saved.' : 'تمام، انحسبت دعوة صديقك.',
                    textAlign: TextAlign.center, style: Txt.headline),
              ] else if (s.canEnter) ...[
                const SizedBox(height: 22),
                Text(isEn ? 'Did a friend invite you?' : 'أحد عزمك؟', style: Txt.title3),
                const SizedBox(height: 8),
                TextField(
                    controller: _code,
                    textDirection: TextDirection.ltr,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 6,
                    onChanged: (_) => setState(() => _error = null),
                    onSubmitted: (_) => _use(),
                    decoration: InputDecoration(
                        hintText: isEn ? 'Friend’s code' : 'كود صديقك', counterText: '', errorText: _error)),
                // Only once the code is complete, so the sheet has one clear button before that.
                if (_code.text.trim().length == 6) ...[
                  const SizedBox(height: 10),
                  OutlinedButton(
                      onPressed: _busy ? null : _use, child: Text(isEn ? 'Save code' : 'احفظ الكود')),
                ],
              ],
            ]);
          }),
    ]);
  }
}
