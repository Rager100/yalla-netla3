import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'package:yalla_netla3/theme/app_icons.dart';
import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';
import 'package:yalla_netla3/l10n/tr.dart';

/// Sign in / sign up, shown as a full-screen sheet over the current screen.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final repo = repoOf(context);
    try {
      if (_signUp) {
        final active = await repo.signUp(_email.text, _password.text, _name.text);
        if (!mounted) return;
        if (!active) {
          setState(() {
            _busy = false;
            _signUp = false;
          });
          toast(context, tr('دزّينا لك رابط تأكيد على الإيميل. أكّده وارجع سجّل دخول.'));
          return;
        }
      } else {
        await repo.signIn(_email.text, _password.text);
      }
      if (mounted) _close();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toastError(context, e);
      }
    }
  }

  bool get _appleAvailable => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> _apple() async {
    setState(() => _busy = true);
    try {
      await repoOf(context).signInWithApple();
      if (mounted) _close();
    } on SignInWithAppleAuthorizationException catch (e) {
      if (mounted) setState(() => _busy = false);
      if (e.code != AuthorizationErrorCode.canceled && mounted) toast(context, tr('ما گدرنا ندخلك بـ Apple، جرّب مرة ثانية'));
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toastError(context, e);
      }
    }
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6, top: 14),
        child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(Gap.pad, 4, Gap.pad, 24),
            children: [
              Row(
                children: [
                  const Spacer(),
                  CloseCircleButton(onTap: _close),
                ],
              ),
              const YallaMark(size: 56),
              const SizedBox(height: 14),
              Text(_signUp ? tr('سوّي حسابك') : tr('هلا بيك'), style: Txt.title1),
              const SizedBox(height: 4),
              Text(
                _signUp ? tr('سجّل وابدأ تجمع نقاط من تقييماتك.') : tr('سجّل دخول حتى تحفظ أماكنك، تحجز، وتجمع نقاط.'),
                style: Txt.secondary,
              ),
              const SizedBox(height: 22),
              if (_appleAvailable) ...[
                FilledButton.icon(
                  onPressed: _busy ? null : _apple,
                  icon: const Icon(Icons.apple, size: 22),
                  label: const Text(tr('المتابعة بـ Apple')),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(tr('أو بالإيميل'), style: Txt.footnote)),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 18),
              ],
              SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<bool>(
                  groupValue: _signUp,
                  children: const {
                    false: Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text(tr('دخول'))),
                    true: Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text(tr('حساب جديد'))),
                  },
                  onValueChanged: (v) {
                    if (_busy || v == null) return;
                    setState(() => _signUp = v);
                  },
                ),
              ),
              const SizedBox(height: 6),
              if (_signUp) ...[
                _label(tr('اسمك')),
                TextFormField(
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  maxLength: 40,
                  autofillHints: const [AutofillHints.name],
                  decoration: const InputDecoration(hintText: tr('مثلاً: علي'), counterText: ''),
                  validator: (v) => (v == null || v.trim().isEmpty) ? tr('اكتب اسمك') : null,
                ),
              ],
              _label(tr('الإيميل')),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(hintText: 'name@example.com'),
                validator: (v) => (v == null || !RegExp(r'^\S+@\S+\.\S+$').hasMatch(v.trim())) ? 'الإيميل مو صحيح' : null,
              ),
              _label(tr('الرمز')),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                textDirection: TextDirection.ltr,
                autocorrect: false,
                autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: _signUp ? tr('6 أحرف على الأقل') : null,
                  suffixIcon: IconButton(
                    tooltip: _obscure ? tr('اظهر الرمز') : tr('اخفي الرمز'),
                    icon: Icon(_obscure ? AppIcons.eye : AppIcons.eye_slash, size: 20, color: AppColors.secondary),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => (v == null || v.length < 6) ? tr('6 أحرف على الأقل') : null,
              ),
              const SizedBox(height: 26),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? CupertinoActivityIndicator(color: AppColors.onLabel)
                    : Text(_signUp ? tr('سوّي حساب') : tr('دخول')),
              ),
              const SizedBox(height: 14),
              Text(
                tr('حسابك يحفظ نقاطك وطلعاتك وحجوزاتك على كل أجهزتك.'),
                style: Txt.footnote,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
