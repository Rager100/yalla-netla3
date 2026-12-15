import 'package:flutter/cupertino.dart';
import '../../widgets/outly.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:yalla_netla3/services/supabase_service.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

/// The cashier's side of an offer code: who it belongs to, then confirm.
/// Opened by scanning the guest's QR with the phone camera
/// (yallanetla3://app/redeem/CODE) or by typing the code in the venue dashboard.
class RedeemScreen extends StatefulWidget {
  const RedeemScreen({super.key, required this.code, this.placeId});
  final String code;
  final String? placeId;

  @override
  State<RedeemScreen> createState() => _RedeemScreenState();
}

class _RedeemScreenState extends State<RedeemScreen> {
  Future<Map<String, dynamic>>? _peek;
  Map<String, dynamic>? _done;
  bool _busy = false;
  bool? _wasSignedIn;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final signedIn = context.watch<AppState>().signedIn;
    if (_wasSignedIn != signedIn) {
      _wasSignedIn = signedIn;
      _peek = signedIn ? repoOf(context).peekCode(widget.code) : null;
    }
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  Future<void> _confirm() async {
    if (_busy || _done != null) return;
    setState(() => _busy = true);
    try {
      final r = await repoOf(context).redeemCode(widget.code);
      HapticFeedback.heavyImpact();
      if (mounted) setState(() => _done = r);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toastError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final done = _done;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Gap.pad),
          child: ListView(
            children: [
              Row(children: [const YallaMark(size:42),const Spacer(), CloseCircleButton(onTap: _close)]),
              const SizedBox(height: 12),
              Text(tr('كود زبون'), style: Txt.title1),
              Text(widget.code.toUpperCase(), textDirection: TextDirection.ltr, textAlign: TextAlign.start, style: Txt.secondary),
              const SizedBox(height: 24),
              if (!app.signedIn)
                SignInPrompt(title: tr('للمطاعم'), message: tr('سجّل دخول بحساب المطعم حتى تأكد الكود.'))
              else if (done != null)
                _Result(customer: '${done['customer']}', offer: '${done['offer']}', onClose: _close)
              else
                FutureBuilder<Map<String, dynamic>>(
                  future: _peek,
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Padding(padding: EdgeInsets.all(40), child: CupertinoActivityIndicator(radius: 14));
                    }
                    if (snap.hasError) {
                      return Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(color: AppColors.amberTint, borderRadius: BorderRadius.circular(16)),
                        child: Text(friendlyError(snap.error!), style: TextStyle(fontSize: 16, color: AppColors.amberInk)),
                      );
                    }
                    final p = snap.data!;
                    if (widget.placeId != null && widget.placeId != p['place_id']) {
                      return Text(isEn ? 'This code belongs to another venue.' : 'هذا الكود مال مكان ثاني.', style: Txt.headline);
                    }
                    final expired = p['expired'] == true;
                    final place = app.placeById('${p['place_id']}');
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!expired) ...[
                          Text(isEn ? 'Valid Outly code' : 'كود صالح من Outly', style: Txt.headline.copyWith(color: AppColors.accentInk)),
                          const SizedBox(height: 12),
                        ],
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: panel(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Avatar(name: '${p['customer']}', size: 44),
                                  const SizedBox(width: 12),
                                  Expanded(child: Text('${p['customer']}', style: Txt.title3)),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text('${p['offer']}', style: Txt.headline),
                              if (place != null) Text(place.name, style: Txt.secondary),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (expired)
                          Text(tr('خلص وقت هذا الكود. خلي الزبون يطلّع كود جديد من التطبيق.'),
                              style: TextStyle(fontSize: 16, color: AppColors.danger))
                        else
                          FilledButton(
                            onPressed: _busy ? null : _confirm,
                            child: _busy ? CupertinoActivityIndicator(color: AppColors.onLabel) : Text(isEn ? 'Confirm visit and redeem' : 'أكّد الزيارة واستخدم العرض'),
                          ),
                        const SizedBox(height: 10),
                        Text(trf('الزبون ياخذ {0} نقطة، وينحسب بأرقام مطعمك.', [(plusPoints(20))]), style: Txt.footnote, textAlign: TextAlign.center),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.customer, required this.offer, required this.onClose});
  final String customer;
  final String offer;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: panel(color:AppColors.accentTint),
          child: Column(
            children: [
              Icon(AppIcons.checkmark_seal_fill, size: 48, color: AppColors.accentInk),
              const SizedBox(height: 8),
              Text(isEn ? 'Visit confirmed' : 'تم تأكيد الزيارة', style: Txt.title2),
              Text(trf('انطي {0}: {1}', [customer, offer]), style: Txt.callout, textAlign: TextAlign.center),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton(onPressed: onClose, child: Text(tr('رجوع'))),
      ],
    );
  }
}

/// Type a guest's code when there is no camera handy.
Future<String?> showCodeEntry(BuildContext context) async {
  var input = '';
  final code = await showAppSheet<String>(
    context,
    title: tr('كود زبون'),
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('اكتب الكود اللي يطلع تحت الـ QR بتلفون الزبون.'), style: Txt.secondary),
        const SizedBox(height: 12),
        TextField(
          onChanged: (value) => input = value,
          autofocus: true,
          textDirection: TextDirection.ltr,
          textCapitalization: TextCapitalization.characters,
          maxLength: 6,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 4),
          decoration: const InputDecoration(hintText: 'AB12CD'),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        const SizedBox(height: 8),
        FilledButton(onPressed: () => Navigator.pop(ctx, input.trim()), child: Text(tr('تحقق'))),
      ],
    ),
  );
  final parsed = parseRedeemCode(code);
  if (code != null && parsed == null && context.mounted) {
    toast(context, isEn ? 'Invalid code' : 'الكود مو صحيح');
  }
  return parsed;
}
