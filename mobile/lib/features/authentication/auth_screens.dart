import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/env.dart';
import '../../core/errors/app_exception.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';
import 'splash_welcome.dart';

/// Elephant-on-card layout shared by Login and Register (Figma "Welcome Back!" / "Welcome to BOLO").
class _AuthFrame extends StatelessWidget {
  const _AuthFrame({required this.kicker, required this.title, required this.subtitle, required this.children});
  final String kicker, title, subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: true,
        body: JungleBackground(
          child: SafeArea(
            child: Stack(children: [
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: Column(children: [
                  const SizedBox(height: 10),
                  const Mascot('elephant', size: 120),
                  Transform.translate(
                    offset: const Offset(0, -8),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
                      decoration: BoxDecoration(
                        color: BoloColors.mint,
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(color: const Color(0xFFFFF3B0), width: 6),
                        boxShadow: const [BoxShadow(color: Color(0xFF3E9B55), offset: Offset(0, 8))],
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(kicker, textAlign: TextAlign.center, style: BoloText.body(13, color: BoloColors.deepOrange, weight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text(title, textAlign: TextAlign.center, style: BoloText.display(40, color: BoloColors.darkBlue)),
                        const SizedBox(height: 8),
                        Text(subtitle, textAlign: TextAlign.center, style: BoloText.body(13.5, color: BoloColors.mutedText)),
                        const SizedBox(height: 18),
                        ...children,
                      ]),
                    ),
                  ),
                ]),
              ),
              Positioned(left: 12, top: 8, child: RoundIconButton(icon: Icons.arrow_back_ios_new_rounded, onTap: () => context.canPop() ? context.pop() : context.go(R.welcome), tooltip: 'Back')),
            ]),
          ),
        ),
      );
}

Widget _label(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 8),
      child: Text(t, style: BoloText.body(14, color: BoloColors.brownText, weight: FontWeight.w700)),
    );

String? _validateEmail(String? v) {
  final s = (v ?? '').trim();
  if (s.isEmpty) return 'Please enter your email';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) return 'That email does not look right';
  return null;
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false, _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _signIn(String email, String password) async {
    setState(() => _busy = true);
    try {
      await ref.read(authServiceProvider).signIn(email, password);
    } on AppException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forgot() async {
    final err = _validateEmail(_email.text);
    if (err != null) {
      showMessage(context, 'Enter your email above first, then tap "Forgot password?"');
      return;
    }
    try {
      await ref.read(authServiceProvider).sendPasswordReset(_email.text);
      if (mounted) showMessage(context, 'Password reset email sent. Check your inbox.');
    } on AppException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(
        kicker: 'GROWN-UPS ONLY',
        title: 'Welcome\nBack!',
        subtitle: "Sign in to continue your child's learning journey.",
        children: [
          Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _label('Email address'),
              TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email], decoration: const InputDecoration(hintText: 'parent@example.com'), validator: _validateEmail),
              _label('Password'),
              TextFormField(
                controller: _pass,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(hintText: 'Enter your password', suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _obscure = !_obscure))),
                validator: (v) => (v ?? '').isEmpty ? 'Please enter your password' : null,
              ),
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _forgot, child: Text('Forgot password?', style: BoloText.body(13, color: BoloColors.blue)))),
            ]),
          ),
          BoloButton.blue('Sign In', () {
            if (_form.currentState!.validate()) _signIn(_email.text, _pass.text);
          }, loading: _busy),
          if (Env.demoAccountEnabled) ...[
            const SizedBox(height: 10),
            BoloButton.white('Use development demo account', _busy ? null : () => _signIn(Env.demoAccountEmail, Env.demoAccountPassword)),
          ],
          TextButton(onPressed: () => context.pushReplacement(R.register), child: Text('New to BOLO? Create an account', style: BoloText.body(13, color: BoloColors.blue))),
        ],
      );
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false, _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(authServiceProvider).register(_email.text, _pass.text);
    } on AppException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(
        kicker: 'ASSALAM-O-ALAIKUM!',
        title: 'Welcome\nto BOLO',
        subtitle: "Let's make Urdu speaking practice playful, simple, and full of little wins.",
        children: [
          Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _label('Parent email'),
              TextFormField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'parent@example.com'), validator: _validateEmail),
              _label('Password'),
              TextFormField(
                controller: _pass,
                obscureText: _obscure,
                decoration: InputDecoration(hintText: 'At least 8 characters', suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _obscure = !_obscure))),
                validator: (v) => (v ?? '').length < 8 ? 'Use at least 8 characters' : null,
              ),
              _label('Confirm password'),
              TextFormField(controller: _confirm, obscureText: _obscure, decoration: const InputDecoration(hintText: 'Repeat your password'), validator: (v) => v != _pass.text ? 'Passwords do not match' : null),
              const SizedBox(height: 18),
            ]),
          ),
          BoloButton(label: 'Start Adventure', onPressed: _register, loading: _busy),
          TextButton(onPressed: () => context.pushReplacement(R.login), child: Text('Already have an account? Sign in', style: BoloText.body(13, color: BoloColors.blue))),
        ],
      );
}

/// "Select your mode": Child Mode / Parent Mode. Parent Mode sits behind the parent gate.
class ModeSelectScreen extends ConsumerWidget {
  const ModeSelectScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        body: JungleBackground(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const BoloLogo(size: 60),
                const SizedBox(height: 28),
                const _Pill('SELECT YOUR MODE'),
                const SizedBox(height: 22),
                _ModeButton('Child Mode', Icons.child_care_rounded, () {
                  ref.read(parentUnlockedProvider.notifier).state = false;
                  context.go(R.home);
                }),
                const SizedBox(height: 16),
                _ModeButton('Parent Mode', Icons.family_restroom_rounded, () => context.push(R.parentGate)),
                const SizedBox(height: 28),
                TextButton.icon(
                  onPressed: () async {
                    await ref.read(authServiceProvider).signOut();
                    ref.read(parentUnlockedProvider.notifier).state = false;
                  },
                  icon: const Icon(Icons.logout_rounded, color: BoloColors.darkBlue),
                  label: Text('Log out', style: BoloText.body(15, color: BoloColors.darkBlue, weight: FontWeight.w700)),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
        decoration: BoxDecoration(color: BoloColors.green, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: BoloColors.darkGreen, offset: Offset(0, 4))]),
        child: Text(text, style: BoloText.body(14, color: Colors.white, weight: FontWeight.w700)),
      );
}

class _ModeButton extends StatelessWidget {
  const _ModeButton(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => BoloCard(
        onTap: onTap,
        radius: 20,
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: BoloColors.darkBlue, size: 28),
          const SizedBox(width: 12),
          Text(label, style: BoloText.display(22, color: BoloColors.darkBlue)),
        ]),
      );
}
