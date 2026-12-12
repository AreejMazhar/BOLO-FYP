import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';

/// Keeps children out of account settings and progress data: a grown-up must answer a
/// multiplication question that young children (5-8) are unlikely to solve.
class ParentGateScreen extends ConsumerStatefulWidget {
  const ParentGateScreen({super.key, this.next});
  final String? next;
  @override
  ConsumerState<ParentGateScreen> createState() => _ParentGateScreenState();
}

class _ParentGateScreenState extends ConsumerState<ParentGateScreen> {
  final _rng = Random();
  late int _a = 6 + _rng.nextInt(6);
  late int _b = 6 + _rng.nextInt(6);
  final _answer = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  void _submit() {
    if (int.tryParse(_answer.text.trim()) == _a * _b) {
      ref.read(parentUnlockedProvider.notifier).state = true;
      context.pushReplacement(widget.next ?? R.parent);
    } else {
      setState(() {
        _error = 'That is not right. Please try a new question.';
        _a = 6 + _rng.nextInt(6);
        _b = 6 + _rng.nextInt(6);
        _answer.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) => BoloScaffold(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Align(alignment: Alignment.centerLeft, child: RoundIconButton(icon: Icons.arrow_back_ios_new_rounded, onTap: () => context.pop(), tooltip: 'Back')),
            const Spacer(),
            const Mascot('elephant', size: 110),
            const SizedBox(height: 10),
            BoloCard(
              child: Column(children: [
                Text('GROWN-UPS ONLY', style: BoloText.body(13, color: BoloColors.deepOrange, weight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('What is $_a × $_b ?', style: BoloText.display(32, color: BoloColors.darkBlue)),
                const SizedBox(height: 12),
                TextField(
                  controller: _answer,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  autofocus: true,
                  style: BoloText.display(24),
                  decoration: const InputDecoration(hintText: 'Your answer'),
                  onSubmitted: (_) => _submit(),
                ),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, textAlign: TextAlign.center, style: BoloText.body(13, color: BoloColors.coral, weight: FontWeight.w600))),
                const SizedBox(height: 14),
                BoloButton.blue('Continue', _submit),
              ]),
            ),
            const Spacer(flex: 2),
          ]),
        ),
      );
}
