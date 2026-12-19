import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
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
  final token = TextEditingController(),
      password = TextEditingController(),
      confirm = TextEditingController();
  bool sent = false, busy = false;
  String? error;
  bool manual = false;
  int seconds = 0;
  Timer? cooldown;

  void waitBeforeResend() {
    cooldown?.cancel();
    seconds = 60;
    cooldown = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => seconds--);
      if (seconds == 0) timer.cancel();
    });
  }

  String messageFor(Object failure) {
    if (failure is AuthException) {
      if (failure.statusCode == '429' ||
          failure.code == 'over_email_send_rate_limit' ||
          failure.code == 'over_request_rate_limit') {
        if (!sent) waitBeforeResend();
        return isEn
            ? 'Too many requests. Check the last email first. Wait before requesting another.'
            : 'وصلت للحد المؤقت. راجع آخر إيميل وانتظر قبل طلب رسالة ثانية.';
      }
      if (failure.code == 'otp_expired') {
        return isEn
            ? 'This code or link expired or was already used. Use the newest email only.'
            : 'انتهت الصلاحية أو انستخدم الرابط أو الرمز. استخدم آخر إيميل فقط.';
      }
      if (failure.code == 'same_password') {
        return isEn ? 'Choose a different password.' : 'اختار كلمة مرور تختلف عن القديمة.';
      }
    }
    if (failure is FormatException) {
      return isEn
          ? 'Enter the email code or original Outly link. A browser address will not work.'
          : 'أدخل رمز البريد أو الرابط الأصلي من رسالة أوتلي. عنوان المتصفح ما يشتغل هنا.';
    }
    if (widget.verified) {
      return isEn ? 'Could not save the password. Try again.' : 'تعذّر حفظ كلمة المرور. حاول مرة ثانية.';
    }
    if (sent) {
      return isEn
          ? 'Could not verify. Check your connection and the latest email.'
          : 'ما تمّ التحقق. تأكد من اتصالك ومن آخر رسالة.';
    }
    return isEn
        ? 'Unable to send. Check your connection and try later.'
        : 'تعذّر الإرسال. تأكد من اتصالك وحاول لاحقاً.';
  }

  @override
  void dispose() {
    cooldown?.cancel();
    for (final c in [email, token, password, confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || (!widget.verified && !sent && seconds > 0)) return;
    final repo = repoOf(context);
    setState(() {
      error = null;
      busy = true;
    });
    try {
      if (widget.verified) {
        if (password.text.length < 8 || password.text != confirm.text) {
          setState(() => error = isEn
              ? 'Use at least 8 characters and match both fields.'
              : 'اكتب نفس كلمة المرور بالحقلين، 8 أحرف على الأقل.');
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
        if (mounted) {
          setState(() {
            sent = true;
            manual = false;
            waitBeforeResend();
          });
        }
      } else {
        if (!manual || token.text.trim().isEmpty) return;
        await repo.verifyRecovery(email.text.trim().toLowerCase(), token.text.trim());
        // AuthChangeEvent.passwordRecovery opens the password form.
      }
    } catch (failure) {
      if (mounted) setState(() => error = messageFor(failure));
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
        Text(
            widget.verified
                ? (isEn ? 'New password' : 'كلمة مرور جديدة')
                : (isEn ? 'Reset password' : 'استعادة كلمة المرور'),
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
          Icon(Icons.mark_email_unread_outlined, size: 50, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 16),
          Text(email.text.trim(), textDirection: TextDirection.ltr, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Text(isEn
              ? 'If your account exists, open the newest reset email on this device. Tap the button once to return to Outly and choose a new password.'
              : 'إذا حسابك موجود، افتح أحدث رسالة استعادة على نفس الجهاز. اضغط زر الاستعادة مرة وحدة حتى ترجع لأوتلي وتختار كلمة مرور جديدة.'),
          const SizedBox(height: 14),
          if (!manual)
            OutlinedButton(
                onPressed: busy ? null : () => setState(() => manual = true),
                child: Text(isEn ? 'Enter a code or unused link' : 'عندي رمز أو رابط ما فتحته'))
          else ...[
            TextField(
                controller: token,
                enabled: !busy,
                autocorrect: false,
                enableSuggestions: false,
                textDirection: TextDirection.ltr,
                obscureText: true,
                autofillHints: const [AutofillHints.oneTimeCode],
                onSubmitted: (_) => submit(),
                decoration: InputDecoration(
                    labelText: isEn ? 'Reset link or email code' : 'رابط الاستعادة أو رمز البريد')),
            const SizedBox(height: 6),
            Text(isEn
                ? 'Do not share this code or paste an address from the browser.'
                : 'لا تشارك الرمز ويا أحد ولا تلصق عنوان المتصفح.'),
          ],
          TextButton(
              onPressed: busy || seconds > 0
                  ? null
                  : () => setState(() {
                        sent = false;
                        manual = false;
                        error = null;
                        token.clear();
                      }),
              child: Text(seconds > 0
                  ? (isEn ? 'Request again in ${seconds}s' : 'طلب جديد بعد $seconds ث')
                  : (isEn ? 'Request another link' : 'اطلب رابط جديد')))
        ],
        if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        const SizedBox(height: 18),
        if (!sent || manual)
          FilledButton(
              onPressed: busy || (!sent && seconds > 0) ? null : submit,
              child: Text(busy
                  ? '…'
                  : !sent && seconds > 0
                      ? (isEn ? 'Wait ${seconds}s' : 'انتظر $seconds ث')
                      : widget.verified
                          ? (isEn ? 'Save password' : 'حفظ كلمة المرور')
                          : sent
                              ? (isEn ? 'Verify' : 'تحقق')
                              : (isEn ? 'Send reset link' : 'إرسال رابط الاستعادة')))
      ])));
}
