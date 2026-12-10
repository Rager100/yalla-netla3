import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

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
          toast(context, 'دزّينا لك رابط تأكيد على الإيميل. أكّده وارجع سجّل دخول.');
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
              Text(_signUp ? 'سوّي حسابك' : 'هلا بيك', style: Txt.title1),
              const SizedBox(height: 4),
              Text(
                _signUp ? 'سجّل وابدأ تجمع نقاط من تقييماتك.' : 'سجّل دخول حتى تحفظ أماكنك، تحجز، وتجمع نقاط.',
                style: Txt.secondary,
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<bool>(
                  groupValue: _signUp,
                  children: const {
                    false: Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('دخول')),
                    true: Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('حساب جديد')),
                  },
                  onValueChanged: (v) {
                    if (_busy || v == null) return;
                    setState(() => _signUp = v);
                  },
                ),
              ),
              const SizedBox(height: 6),
              if (_signUp) ...[
                _label('اسمك'),
                TextFormField(
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  maxLength: 40,
                  autofillHints: const [AutofillHints.name],
                  decoration: const InputDecoration(hintText: 'مثلاً: علي', counterText: ''),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'اكتب اسمك' : null,
                ),
              ],
              _label('الإيميل'),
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
              _label('الرمز'),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                textDirection: TextDirection.ltr,
                autocorrect: false,
                autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: _signUp ? '6 أحرف على الأقل' : null,
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'اظهر الرمز' : 'اخفي الرمز',
                    icon: Icon(_obscure ? CupertinoIcons.eye : CupertinoIcons.eye_slash, size: 20, color: AppColors.secondary),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => (v == null || v.length < 6) ? '6 أحرف على الأقل' : null,
              ),
              const SizedBox(height: 26),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const CupertinoActivityIndicator(color: Colors.white)
                    : Text(_signUp ? 'سوّي حساب' : 'دخول'),
              ),
              const SizedBox(height: 14),
              const Text(
                'حسابك يحفظ نقاطك وطلعاتك وحجوزاتك على كل أجهزتك.',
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
