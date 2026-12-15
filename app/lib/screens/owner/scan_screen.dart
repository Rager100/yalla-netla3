import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:yalla_netla3/screens/owner/redeem_screen.dart';
import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/utils/logic.dart';
import 'package:yalla_netla3/l10n/tr.dart';

/// The cashier scans a guest's offer QR inside the app, so it no longer
/// depends on the phone's camera app opening our link. Typing the code stays
/// one tap away for a broken camera or a dim screen.
class ScanCodeScreen extends StatefulWidget {
  const ScanCodeScreen({super.key});

  @override
  State<ScanCodeScreen> createState() => _ScanCodeScreenState();
}

class _ScanCodeScreenState extends State<ScanCodeScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _handled = false;
  String? _wrong;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    for (final b in capture.barcodes) {
      final code = parseRedeemCode(b.rawValue);
      if (code != null) {
        _handled = true;
        HapticFeedback.mediumImpact();
        await _controller.stop();
        if (!mounted) return;
        context.pop(code);
        return;
      }
    }
    if (mounted && _wrong == null) {
      setState(() => _wrong = tr('هذا مو كود Outly. خلي الزبون يفتح العرض ويطلّع الكود.'));
    }
  }

  Future<void> _type() async {
    if (_handled) return;
    _handled = true;
    if (_controller.value.isRunning) await _controller.stop();
    if (!mounted) return;
    final code = await showCodeEntry(context);
    if (!mounted) return;
    if (code != null) {
      context.pop(code);
    } else {
      _handled = false;
      await _controller.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => _CameraProblem(onType: _type),
          ),
          // Aim box
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xffe5ff56), width: 3),
                borderRadius: BorderRadius.circular(28),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      _RoundButton(icon: AppIcons.xmark, label: tr('سد'), onTap: () => context.pop()),
                      const Spacer(), const Text('Outly',style:TextStyle(color:Colors.white,fontFamily:'Outly',fontStyle:FontStyle.italic,fontSize:28)),const Spacer(),
                      ValueListenableBuilder(
                        valueListenable: _controller,
                        builder: (_, state, __) => _RoundButton(
                          icon: state.torchState == TorchState.on ? AppIcons.bolt_fill : AppIcons.bolt,
                          label: tr('الضوء'),
                          onTap: _controller.toggleTorch,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(tr('وجّه الكاميرا على كود الزبون'),
                      style: Txt.title3.copyWith(color: Colors.white), textAlign: TextAlign.center),
                  const SizedBox(height: 6),
                  Text(_wrong ?? (isEn ? 'Check the guest and offer before confirming.' : 'راجع اسم الزبون والعرض قبل تأكيد الزيارة.'),
                      style: Txt.secondary.copyWith(color: Colors.white70), textAlign: TextAlign.center),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: CupertinoButton(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(27),
                      onPressed: _type,
                      child: Text(tr('اكتب الكود بيدك'), style: Txt.headline.copyWith(color: Colors.white)),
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

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

class _CameraProblem extends StatelessWidget {
  const _CameraProblem({required this.onType});
  final VoidCallback onType;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(AppIcons.camera, color: Colors.white, size: 44),
              const SizedBox(height: 12),
              Text(tr('الكاميرا مو شغالة'), style: Txt.title3.copyWith(color: Colors.white)),
              const SizedBox(height: 6),
              Text(tr('اسمح للتطبيق يستخدم الكاميرا من الإعدادات، أو اكتب الكود بيدك.'),
                  style: Txt.secondary.copyWith(color: Colors.white70), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              CupertinoButton.filled(onPressed: onType, child: Text(tr('اكتب الكود'))),
            ],
          ),
        ),
      ),
    );
  }
}
