import 'package:provider/provider.dart';
import 'package:yalla_netla3/state/app_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import 'package:yalla_netla3/widgets/app_motion.dart';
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
  final _confirm = TextEditingController();
  String? _pending;
  bool _signUp = false;
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _confirm.dispose();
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
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final repo = repoOf(context);
    final email = _email.text.trim().toLowerCase();
    try {
      if (_signUp) {
        final active = await repo.signUp(email, _password.text, _name.text.trim());
        if (!mounted) return;
        if (!active) {
          setState(() {
            _busy = false;
            _signUp = false;
            _pending = email;
            _password.clear();
            _confirm.clear();
          });
          return;
        }
      } else {
        await repo.signIn(email, _password.text);
      }
      if (mounted) _close();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          if (e is AuthException &&
              (e.code == 'email_not_confirmed' || e.message.toLowerCase().contains('email not confirmed'))) {
            _pending = email;
          }
        });
        toastError(context, e);
      }
    }
  }

  Future<void> _resend() async {
    if (_busy || _pending == null) return;
    setState(() => _busy = true);
    try {
      await repoOf(context).resendConfirmation(_pending!);
      if (mounted) {
        toast(context, isEn ? 'Check your inbox for a confirmation link.' : 'شيّك بريدك حتى تأكّد الحساب.');
      }
    } catch (e) {
      if (mounted) toastError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool get _appleAvailable =>
      const bool.fromEnvironment('ENABLE_APPLE_SIGN_IN') && !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Future<void> _apple() async {
    setState(() => _busy = true);
    try {
      await repoOf(context).signInWithApple();
      if (!mounted) return;
      // Apple returns the display name separately on first authorization.
      context.read<AppState>().refreshProfile();
      _close();
    } on SignInWithAppleAuthorizationException catch (e) {
      if (mounted) setState(() => _busy = false);
      if (e.code != AuthorizationErrorCode.canceled && mounted) {
        toast(context, tr('ما گدرنا ندخلك بـ Apple، جرّب مرة ثانية'));
      }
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
              SectionReveal(
                  key: ValueKey(_signUp),
                  child: Text(_signUp ? tr('سوّي حسابك') : tr('هلا بيك'), style: Txt.title1)),
              const SizedBox(height: 4),
              Text(
                _signUp
                    ? tr('سجّل وابدأ تجمع نقاط من تقييماتك.')
                    : tr('سجّل دخول حتى تحفظ أماكنك، تحجز، وتجمع نقاط.'),
                style: Txt.secondary,
              ),
              const SizedBox(height: 22),
              if (_appleAvailable) ...[
                FilledButton.icon(
                  onPressed: _busy ? null : _apple,
                  icon: const Icon(Icons.apple, size: 22),
                  label: Text(tr('المتابعة بـ Apple')),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(tr('أو بالإيميل'), style: Txt.footnote)),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 18),
              ],
              SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<bool>(
                  groupValue: _signUp,
                  children: {
                    false: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(tr('دخول'))),
                    true: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8), child: Text(tr('حساب جديد'))),
                  },
                  onValueChanged: (v) {
                    if (_busy || v == null) return;
                    if (v == _signUp) return;
                    setState(() {
                      _signUp = v;
                      _obscure = true;
                      _password.clear();
                      _confirm.clear();
                      _pending = null;
                    });
                  },
                ),
              ),
              const SizedBox(height: 6),
              if (_pending != null) ...[
                Text(
                    isEn
                        ? 'Check $_pending for the confirmation link, then sign in.'
                        : 'شيّك $_pending وأكّد الإيميل من الرابط، بعدها سجّل دخول.',
                    style: Txt.callout),
                TextButton(
                    onPressed: _busy ? null : _resend,
                    child: Text(isEn ? 'Resend confirmation' : 'إعادة إرسال رابط التأكيد')),
              ],
              if (_signUp) ...[
                _label(tr('اسمك')),
                TextFormField(
                  key: const ValueKey('signup-name'),
                  enabled: !_busy,
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  maxLength: 40,
                  autofillHints: const [AutofillHints.name],
                  decoration: InputDecoration(hintText: tr('مثلاً: علي'), counterText: ''),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? tr('اكتب اسمك')
                      : v.trim().runes.length > 40
                          ? (isEn ? 'Use up to 40 characters' : 'الاسم لحد ٤٠ حرف')
                          : null,
                ),
              ],
              _label(tr('الإيميل')),
              TextFormField(
                key: const ValueKey('account-email'),
                enabled: !_busy,
                onChanged: (_) {
                  if (_pending != null) setState(() => _pending = null);
                },
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(hintText: 'name@example.com'),
                validator: (v) => (v == null || !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim()))
                    ? (isEn ? 'Enter a valid email' : 'الإيميل مو صحيح')
                    : null,
              ),
              _label(tr('الرمز')),
              TextFormField(
                key: ValueKey(_signUp ? 'signup-password' : 'signin-password'),
                enabled: !_busy,
                textInputAction: _signUp ? TextInputAction.next : TextInputAction.done,
                controller: _password,
                obscureText: _obscure,
                textDirection: TextDirection.ltr,
                autocorrect: false,
                autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                onFieldSubmitted: _signUp ? null : (_) => _submit(),
                decoration: InputDecoration(
                  hintText: _signUp ? tr('6 أحرف على الأقل') : null,
                  suffixIcon: IconButton(
                    tooltip: _obscure ? tr('اظهر الرمز') : tr('اخفي الرمز'),
                    icon: Icon(_obscure ? AppIcons.eye : AppIcons.eye_slash,
                        size: 20, color: AppColors.secondary),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => (v == null || v.length < 6) ? tr('6 أحرف على الأقل') : null,
              ),
              if(!_signUp)Align(alignment:AlignmentDirectional.centerEnd,child:TextButton(onPressed:_busy?null:()=>context.push('/forgot',extra:_email.text.trim()),child:Text(isEn?'Forgot password?':'نسيت كلمة المرور؟'))),
              if (_signUp) ...[
                _label(isEn ? 'Confirm password' : 'تأكيد الرمز'),
                TextFormField(
                  key: const ValueKey('confirm-password'),
                  controller: _confirm,
                  obscureText: _obscure,
                  autocorrect: false,
                  enabled: !_busy,
                  textDirection: TextDirection.ltr,
                  autofillHints: const [AutofillHints.newPassword],
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) =>
                      v == _password.text ? null : (isEn ? 'Passwords do not match' : 'الرمزين مو نفس الشي'),
                ),
              ],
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
