import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/vocabulary_model.dart';
import '../widgets/bolo_widgets.dart';
import 'activity_common.dart';

/// The "spoken" part of an instruction. With reference audio: a Listen button (auto-plays).
/// Without audio assets (not yet collected): the target words are shown as text so the activity
/// remains fully playable; the Listen button is shown disabled with "Audio coming soon".
class WordPrompt extends StatelessWidget {
  const WordPrompt({super.key, required this.targets, this.autoPlay = true, this.showText});
  final List<VocabularyTarget> targets;
  final bool autoPlay;

  /// Force-show/hide the text. Default: show text only when audio is unavailable.
  final bool? showText;

  @override
  Widget build(BuildContext context) {
    final hasAudio = targets.isNotEmpty && targets.every((t) => t.hasReferenceAudio);
    final text = showText ?? !hasAudio;
    return Column(children: [
      AudioPromptButton(targets: targets, autoPlay: autoPlay),
      if (text) ...[
        const SizedBox(height: 10),
        BoloCard(
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 18, children: [
            for (final t in targets)
              Column(mainAxisSize: MainAxisSize.min, children: [
                UrduText(t.urduWord, size: 34),
                Text(t.englishWord, style: BoloText.body(12, color: BoloColors.mutedText)),
              ]),
          ]),
        ),
      ],
    ]);
  }
}
