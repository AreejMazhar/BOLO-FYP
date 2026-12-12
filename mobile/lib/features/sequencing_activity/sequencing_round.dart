import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/activity_engine.dart';
import '../../models/vocabulary_model.dart';
import '../../shared/components/activity_common.dart';
import '../../shared/components/word_prompt.dart';
import '../../shared/widgets/bolo_widgets.dart';

/// Activity D: Sequencing. Hear (or read) the sequence, then drag the shuffled picture cards into order.
class SequencingRoundView extends StatefulWidget {
  const SequencingRoundView({super.key, required this.round, required this.onDone, required this.mascot});
  final SequencingRound round;
  final RoundDone onDone;
  final String mascot;

  @override
  State<SequencingRoundView> createState() => _SequencingRoundViewState();
}

class _SequencingRoundViewState extends State<SequencingRoundView> {
  late List<VocabularyTarget> _order = [...widget.round.shuffled];
  Map<String, bool>? _result;
  bool _showPrompt = true;
  Timer? _timer;
  int _moves = 0;
  int _resets = 0;
  final _sw = Stopwatch()..start();

  bool get _hasAudio => widget.round.sequence.every((t) => t.hasReferenceAudio);

  @override
  void initState() {
    super.initState();
    if (!_hasAudio) _hideLater();
  }

  void _hideLater() {
    _timer?.cancel();
    _timer = Timer(Duration(seconds: 3 + widget.round.sequence.length * 2), () {
      if (mounted) setState(() => _showPrompt = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _reset() => setState(() {
        _order = [...widget.round.shuffled];
        _result = null;
        _resets++;
      });

  @override
  Widget build(BuildContext context) {
    final r = widget.round;
    final good = _result?.values.every((v) => v) ?? false;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(children: [
        MascotBubble(mascot: widget.mascot, english: 'Listen to the order. Then drag the pictures into the same order.', urdu: 'ترتیب سنو اور تصویریں اسی ترتیب سے لگاؤ'),
        const SizedBox(height: 14),
        if (_showPrompt || _hasAudio)
          WordPrompt(targets: r.sequence, autoPlay: true)
        else
          BoloButton.white('Show the words again', () {
            setState(() => _showPrompt = true);
            _hideLater();
          }, icon: Icons.visibility_rounded),
        const SizedBox(height: 18),
        Text('First  →  Last', style: BoloText.body(14, color: BoloColors.mutedText, weight: FontWeight.w700)),
        const SizedBox(height: 8),
        SizedBox(
          height: 150,
          child: ReorderableListView(
            scrollDirection: Axis.horizontal,
            buildDefaultDragHandles: true,
            onReorder: _result != null
                ? (_, __) {}
                : (oldIndex, newIndex) => setState(() {
                      if (newIndex > oldIndex) newIndex--;
                      _order.insert(newIndex, _order.removeAt(oldIndex));
                      _moves++;
                    }),
            proxyDecorator: (child, _, __) => Material(color: Colors.transparent, child: Transform.scale(scale: 1.08, child: child)),
            children: [
              for (var i = 0; i < _order.length; i++)
                Padding(
                  key: ValueKey(_order[i].targetId),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: PictureTile(
                    target: _order[i],
                    size: 104,
                    badge: '${i + 1}',
                    state: _result == null ? TileState.normal : (_result![widget.round.sequence[i].targetId] == true ? TileState.correct : TileState.wrong),
                    onTap: null,
                  ),
                ),
            ],
          ),
        ),
        Text('Press and hold a picture, then drag it.', style: BoloText.body(12.5, color: BoloColors.mutedText)),
        const Spacer(),
        if (_result == null)
          Row(children: [
            Expanded(child: BoloButton.white('Reset', _reset, icon: Icons.refresh_rounded)),
            const SizedBox(width: 12),
            Expanded(flex: 2, child: BoloButton(label: 'Submit', onPressed: () => setState(() => _result = r.evaluate(_order)), icon: Icons.check_rounded)),
          ])
        else
          RoundFeedbackBar(
            good: good,
            nextLabel: 'Continue',
            onNext: () => widget.onDone(RoundResult(perTarget: _result!, details: {'order': _order.map((t) => t.targetId).toList(), 'moves': _moves, 'resets': _resets, 'timeMs': _sw.elapsedMilliseconds})),
          ),
      ]),
    );
  }
}
