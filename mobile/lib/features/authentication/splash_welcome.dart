import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/constants/app_strings.dart';
import '../../shared/widgets/bolo_widgets.dart';

class BoloLogo extends StatelessWidget {
  const BoloLogo({super.key, this.size = 84});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Bolo',
        child: Stack(children: [
          Text('BOLO', style: BoloText.display(size, color: const Color(0xFFFFC23A), weight: FontWeight.w700).copyWith(letterSpacing: 2, shadows: const [Shadow(color: Color(0xFFE08A10), offset: Offset(0, 5))])),
          Text('BOLO', style: BoloText.display(size, color: BoloColors.deepOrange, weight: FontWeight.w700).copyWith(letterSpacing: 2)),
        ]),
      );
}

/// Jungle backdrop shared by splash, welcome and auth screens.
class JungleBackground extends StatelessWidget {
  const JungleBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(child: Container(color: BoloColors.mint)),
        Positioned(
          left: 0, right: 0, bottom: 0,
          height: MediaQuery.of(context).size.height * .32,
          child: Container(decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8EDB3C), Color(0xFF6BBE3B)]))),
        ),
        const Positioned(top: 30, left: -20, child: Icon(Icons.cloud_rounded, size: 100, color: Colors.white70)),
        const Positioned(top: 90, right: -10, child: Icon(Icons.cloud_rounded, size: 76, color: Colors.white60)),
        child,
      ]);
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) context.go(R.welcome);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pop = CurvedAnimation(parent: _c, curve: Curves.elasticOut);
    return Scaffold(
      body: JungleBackground(
        child: SafeArea(
          child: Center(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              ScaleTransition(scale: pop, child: const BoloLogo(size: 96)),
              const SizedBox(height: 32),
              SlideTransition(
                position: Tween(begin: const Offset(0, .6), end: Offset.zero).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack)),
                child: FadeTransition(opacity: _c, child: const Mascot('elephant', size: 230)),
              ),
              const SizedBox(height: 30),
            ]),
          ),
        ),
      ),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: JungleBackground(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      const SizedBox(height: 12),
                      Column(children: [
                        const BoloLogo(size: 64),
                        Text(AppStrings.subTagline, textAlign: TextAlign.center, style: BoloText.body(13, color: BoloColors.darkBlue, weight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text('Every Child Deserves to Be Heard.', textAlign: TextAlign.center, style: BoloText.display(20, color: BoloColors.blue)),
                      ]),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Stack(alignment: Alignment.bottomCenter, children: [
                          const Align(alignment: Alignment.topLeft, child: Mascot('giraffe', size: 150)),
                          const Align(alignment: Alignment.topRight, child: Padding(padding: EdgeInsets.only(top: 40), child: Mascot('monkey', size: 130))),
                          const Padding(padding: EdgeInsets.only(top: 150), child: Mascot('elephant', size: 200)),
                        ]),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: Row(children: [
                          Expanded(child: BoloButton.white('Sign Up', () => context.push(R.register))),
                          const SizedBox(width: 14),
                          Expanded(child: BoloButton.blue('Login', () => context.push(R.login))),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
