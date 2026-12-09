import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:yalla_netla3/theme/yalla_theme.dart';
import 'package:yalla_netla3/widgets/yalla_widgets.dart';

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
      if (!mounted) return;
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        toastError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Gap.pad, 8, Gap.pad, 24),
            children: [
              Text(_signUp ? 'حساب جديد' : 'هلا بيك 👋', style: Txt.xl),
              const SizedBox(height: 8),
              Text(
                _signUp ? 'سجّل وابدأ تجمع نقاط من تقييماتك.' : 'سجّل دخول حتى تحفظ أماكنك، تحجز، وتجمع نقاط.',
                style: Txt.small,
              ),
              const SizedBox(height: 28),
              if (_signUp) ...[
                TextFormField(
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  maxLength: 40,
                  decoration: const InputDecoration(labelText: 'اسمك'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'اكتب اسمك' : null,
                ),
                const SizedBox(height: 8),
              ],
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textDirection: TextDirection.ltr,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'الإيميل'),
                validator: (v) => (v == null || !RegExp(r'^\S+@\S+\.\S+$').hasMatch(v.trim())) ? 'الإيميل مو صحيح' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                textDirection: TextDirection.ltr,
                autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'الرمز',
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'اظهر الرمز' : 'اخفي الرمز',
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) => (v == null || v.length < 6) ? '6 أحرف على الأقل' : null,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black))
                    : Text(_signUp ? 'سوّي حساب' : 'دخول'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _busy ? null : () => setState(() => _signUp = !_signUp),
                child: Text(_signUp ? 'عندك حساب؟ سجّل دخول' : 'ما عندك حساب؟ سوّي واحد'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
