import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../l10n/tr.dart';
import '../../widgets/yalla_widgets.dart';

class RecoveryPage extends StatefulWidget {
  const RecoveryPage({super.key, this.email = '', this.verified = false});
  final String email;
  final bool verified;
  @override
  State<RecoveryPage> createState() => _RecoveryPageState();
}

class _RecoveryPageState extends State<RecoveryPage> {
  late final email = TextEditingController(text: widget.email);
  final token = TextEditingController(), password = TextEditingController(), confirm = TextEditingController();
  bool sent = false, busy = false;
  String? error;
  @override
  void dispose() {
    for (final c in [email, token, password, confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    final repo = repoOf(context);
    setState(() {
      error = null;
      busy = true;
    });
    try {
      if (widget.verified) {
        if (password.text.length < 8 || password.text != confirm.text) {
          setState(() => error =
              isEn ? 'Use at least 8 characters and match both fields.' : 'اكتب نفس كلمة المرور بالحقلين، 8 أحرف على الأقل.');
          return;
        }
        await repo.changePassword(password.text);
        if (mounted) {
          toast(context, isEn ? 'Password updated' : 'تم تغيير كلمة المرور');
          context.go('/account');
        }
      } else if (!sent) {
        final address = email.text.trim().toLowerCase();
        if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address)) {
          setState(() => error = isEn ? 'Enter a valid email' : 'تأكد من الإيميل');
          return;
        }
        await repo.requestRecovery(address);
        if (mounted) setState(() => sent = true);
      } else {
        await repo.verifyRecovery(email.text.trim().toLowerCase(), token.text.trim());
        // AuthChangeEvent.passwordRecovery opens the password form.
      }
    } catch (_) {
      if (mounted)
        setState(() => error = widget.verified
            ? (isEn
                ? 'Unable to update. Try a different password or request a new link.'
                : 'تعذّر التغيير. جرّب كلمة مختلفة أو اطلب رابط جديد.')
            : sent
                ? (isEn ? 'Invalid or expired link. Request a new one.' : 'الرابط غير صالح أو منتهي. اطلب رابط جديد.')
                : (isEn ? 'Unable to send. Wait a minute and retry.' : 'تعذّر الإرسال. انتظر دقيقة وجرّب مرة ثانية.'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(leading: BackButton(onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/account');
        }
      })),
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(24), children: [
        Text(widget.verified ? (isEn ? 'New password' : 'كلمة مرور جديدة') : (isEn ? 'Reset password' : 'استعادة كلمة المرور'),
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 20),
        if (widget.verified) ...[
          Text(repoOf(context).currentUser?.email ?? '', textDirection: TextDirection.ltr),
          for (final c in [password, confirm])
            Padding(
                padding: const EdgeInsets.only(top: 14),
                child: TextField(
                    controller: c,
                    enabled: !busy,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: InputDecoration(
                        labelText: c == password
                            ? (isEn ? 'New password (8+ characters)' : 'كلمة جديدة (8 أحرف على الأقل)')
                            : (isEn ? 'Confirm password' : 'أعد كتابة كلمة المرور'))))
        ] else if (!sent)
          TextField(
              controller: email,
              enabled: !busy,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              autocorrect: false,
              decoration: InputDecoration(labelText: isEn ? 'Account email' : 'إيميل الحساب'))
        else ...[
          Text(isEn
              ? 'If your account exists, check your email. Open the reset link on this device. You can also long-press the reset button in the email and paste its original link below. Never share this link.'
              : 'إذا حسابك موجود، راجع بريدك. افتح رابط الاستعادة بنفس الجهاز، أو اضغط مطوّل على زر الاستعادة بالإيميل وانسخ رابطه الأصلي والصقه هنا. لا تشاركه ويا أحد.'),
          const SizedBox(height: 14),
          TextField(
              controller: token,
              enabled: !busy,
              autocorrect: false,
              enableSuggestions: false,
              obscureText: true,
              decoration: InputDecoration(labelText: isEn ? 'Reset link or email code' : 'رابط الاستعادة أو رمز البريد')),
          TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                        sent = false;
                        error = null;
                        token.clear();
                      }),
              child: Text(isEn ? 'Request another link' : 'اطلب رابط جديد'))
        ],
        if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        const SizedBox(height: 18),
        FilledButton(
            onPressed: busy ? null : submit,
            child: Text(busy
                ? '…'
                : widget.verified
                    ? (isEn ? 'Save password' : 'حفظ كلمة المرور')
                    : sent
                        ? (isEn ? 'Verify' : 'تحقق')
                        : (isEn ? 'Send reset link' : 'إرسال رابط الاستعادة')))
      ])));
}
