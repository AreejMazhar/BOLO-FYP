import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/activity_engine.dart';
import '../../models/vocabulary_model.dart';
import '../../shared/components/activity_common.dart';
import '../../shared/components/word_prompt.dart';
import '../../shared/widgets/bolo_widgets.dart';

/// Activity C: Auditory-Verbal Memory. Words are presented (audio, or text when no audio exists),
/// then hidden; the child recalls them from picture options. Advanced requires the correct order.
class MemoryRoundView extends StatefulWidget {
  const MemoryRoundView({super.key, required this.round, required this.onDone, required this.mascot});
  final MemoryRound round;
  final RoundDone onDone;
  final String mascot;

  @override
  State<MemoryRoundView> createState() => _MemoryRoundViewState();
}

class _MemoryRoundViewState extends State<MemoryRoundView> {
  bool _recalling = false;
  final _answers = <VocabularyTarget>[];
  Map<String, bool>? _result;
  Timer? _timer;
  int _shows = 1;

  bool get _hasAudio => widget.round.sequence.every((t) => t.hasReferenceAudio);

  @override
  void initState() {
    super.initState();
    // No audio: show the words as text for a few seconds, then hide them.
    if (!_hasAudio) _scheduleHide();
  }

  void _scheduleHide() {
    _timer?.cancel();
    _timer = Timer(Duration(seconds: 2 + widget.round.sequence.length * 2), () {
      if (mounted) setState(() => _recalling = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tap(VocabularyTarget t) {
    if (_result != null || !_recalling) return;
    setState(() {
      final i = _answers.indexWhere((a) => a.targetId == t.targetId);
      if (i >= 0) {
        _answers.removeAt(i);
      } else if (_answers.length < widget.round.sequence.length) {
        _answers.add(t);
      }
    });
  }

  TileState _state(VocabularyTarget t) {
    final picked = _answers.any((a) => a.targetId == t.targetId);
    if (_result == null) return picked ? TileState.selected : TileState.normal;
    if (picked) return _result![t.targetId] == true ? TileState.correct : TileState.wrong;
    return TileState.normal;
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.round;
    final n = r.sequence.length;
    final good = _result?.values.every((v) => v) ?? false;
    final english = n == 1 ? 'Listen and remember one word.' : (r.ordered ? 'Listen and remember $n words in the same order.' : 'Listen and remember $n words.');
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(children: [
        MascotBubble(mascot: widget.mascot, english: _recalling ? 'Which ${n == 1 ? 'word' : 'words'} did you hear?' : english, urdu: _recalling ? 'تم نے کیا سنا؟' : 'غور سے سنو اور یاد رکھو'),
        const SizedBox(height: 14),
        if (!_recalling) ...[
          WordPrompt(targets: r.sequence, autoPlay: true),
          const SizedBox(height: 16),
          if (_hasAudio) BoloButton(label: "I'm ready", onPressed: () => setState(() => _recalling = true), icon: Icons.check_rounded),
          const Spacer(),
        ] else ...[
          if (_result == null && _shows < 3)
            TextButton.icon(
              onPressed: () => setState(() {
                _recalling = false;
                _shows++;
                _answers.clear();
                if (!_hasAudio) _scheduleHide();
              }),
              icon: const Icon(Icons.replay_rounded),
              label: Text('Hear it again', style: BoloText.body(14, color: BoloColors.blue, weight: FontWeight.w700)),
            ),
          if (r.ordered) Text('Pick them in the order you heard.', style: BoloText.body(13, color: BoloColors.mutedText)),
          Expanded(
            child: Center(
              child: Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
                for (final t in r.options)
                  PictureTile(
                    target: t, size: 100, state: _state(t),
                    badge: r.ordered && _answers.indexWhere((a) => a.targetId == t.targetId) >= 0 ? '${_answers.indexWhere((a) => a.targetId == t.targetId) + 1}' : null,
                    onTap: () => _tap(t),
                  ),
              ]),
            ),
          ),
          if (_result == null)
            BoloButton(label: 'Check', onPressed: _answers.length == n ? () => setState(() => _result = r.evaluate(_answers)) : null)
          else
            RoundFeedbackBar(good: good, onNext: () => widget.onDone(RoundResult(perTarget: _result!, details: {'ordered': r.ordered, 'answers': _answers.map((a) => a.targetId).toList(), 'replays': _shows - 1}))),
        ],
      ]),
    );
  }
}
