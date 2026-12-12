import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/activity_engine.dart';
import '../../models/vocabulary_model.dart';
import '../../shared/components/activity_common.dart';
import '../../shared/components/word_prompt.dart';
import '../../shared/widgets/bolo_widgets.dart';

/// Activity A: Listen and Pick the Picture.
/// Beginner: 1 word / 2 pictures. Intermediate: 1 word / 4 pictures. Advanced: 2 words, pick in order.
class ListenPickRoundView extends StatefulWidget {
  const ListenPickRoundView({super.key, required this.round, required this.onDone, required this.mascot});
  final ListenPickRound round;
  final RoundDone onDone;
  final String mascot;

  @override
  State<ListenPickRoundView> createState() => _ListenPickRoundViewState();
}

class _ListenPickRoundViewState extends State<ListenPickRoundView> {
  final List<VocabularyTarget> _picks = [];
  Map<String, bool>? _result;
  int _replays = 0;

  void _tap(VocabularyTarget t) {
    if (_result != null) return;
    setState(() {
      final i = _picks.indexWhere((p) => p.targetId == t.targetId);
      if (i >= 0) {
        _picks.removeAt(i);
      } else if (_picks.length < widget.round.sequence.length) {
        _picks.add(t);
      }
    });
    if (!widget.round.ordered && _picks.length == 1) _check();
  }

  void _check() {
    setState(() => _result = widget.round.evaluate(_picks));
  }

  TileState _state(VocabularyTarget t) {
    final picked = _picks.any((p) => p.targetId == t.targetId);
    if (_result == null) return picked ? TileState.selected : TileState.normal;
    final inSeq = widget.round.sequence.any((s) => s.targetId == t.targetId);
    if (picked && inSeq && _result![t.targetId] == true) return TileState.correct;
    if (picked) return TileState.wrong;
    return TileState.normal;
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.round;
    final ordered = r.ordered;
    final good = _result?.values.every((v) => v) ?? false;
    final english = ordered ? 'Listen carefully. Find the pictures in the order you hear them.' : 'Listen carefully. Can you find the picture?';
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(children: [
        MascotBubble(mascot: widget.mascot, english: english, urdu: ordered ? 'غور سے سنو، ترتیب سے تصویریں چنو' : 'غور سے سنو، تصویر ڈھونڈو'),
        const SizedBox(height: 14),
        WordPrompt(targets: r.sequence, autoPlay: _replays == 0),
        const SizedBox(height: 18),
        Expanded(
          child: Center(
            child: Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
              for (final t in r.options)
                PictureTile(
                  target: t,
                  size: r.options.length <= 2 ? 120 : 100,
                  state: _state(t),
                  badge: ordered && _picks.indexWhere((p) => p.targetId == t.targetId) >= 0 ? '${_picks.indexWhere((p) => p.targetId == t.targetId) + 1}' : null,
                  onTap: () => _tap(t),
                ),
            ]),
          ),
        ),
        if (_result == null && ordered)
          BoloButton(label: 'Check', onPressed: _picks.length == r.sequence.length ? _check : null)
        else if (_result != null)
          RoundFeedbackBar(
            good: good,
            onNext: () => widget.onDone(RoundResult(perTarget: _result!, details: {'picks': _picks.map((p) => p.targetId).toList(), 'ordered': ordered})),
          )
        else
          const SizedBox(height: 62),
      ]),
    );
  }
}
