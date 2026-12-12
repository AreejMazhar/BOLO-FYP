import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/vocabulary_model.dart';
import '../../providers/providers.dart';
import '../widgets/bolo_widgets.dart';

/// Result a round reports to the runner.
class RoundResult {
  RoundResult({required this.perTarget, this.details = const {}});
  final Map<String, bool> perTarget; // targetId -> correct
  final Map<String, dynamic> details;
  bool get allCorrect => perTarget.values.every((v) => v);
}

typedef RoundDone = void Function(RoundResult result);

/// Mascot + speech bubble giving the instruction.
class MascotBubble extends StatelessWidget {
  const MascotBubble({super.key, required this.mascot, required this.english, this.urdu, this.size = 84});
  final String mascot;
  final String english;
  final String? urdu;
  final double size;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Mascot(mascot, size: size),
        const SizedBox(width: 8),
        Expanded(
          child: BoloCard(
            radius: 20,
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(english, style: BoloText.body(15, weight: FontWeight.w600)),
              if (urdu != null) UrduText(urdu!, size: 20, align: TextAlign.right),
            ]),
          ),
        ),
      ]);
}

/// Plays reference audio for a sequence of targets. When no audio asset exists the button is
/// disabled and says so - it never pretends to play.
class AudioPromptButton extends ConsumerStatefulWidget {
  const AudioPromptButton({super.key, required this.targets, this.label = 'Listen', this.autoPlay = false});
  final List<VocabularyTarget> targets;
  final String label;
  final bool autoPlay;

  @override
  ConsumerState<AudioPromptButton> createState() => _AudioPromptButtonState();
}

class _AudioPromptButtonState extends ConsumerState<AudioPromptButton> {
  bool _playing = false;

  bool get _available => widget.targets.isNotEmpty && widget.targets.every((t) => t.hasReferenceAudio);

  @override
  void initState() {
    super.initState();
    if (widget.autoPlay && _available) WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  @override
  void didUpdateWidget(covariant AudioPromptButton old) {
    super.didUpdateWidget(old);
    if (widget.autoPlay && _available && old.targets.map((t) => t.targetId).join() != widget.targets.map((t) => t.targetId).join()) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _play());
    }
  }

  Future<void> _play() async {
    if (_playing || !_available) return;
    setState(() => _playing = true);
    final audio = ref.read(audioServiceProvider);
    final sound = ref.read(settingsProvider).sound;
    var ok = true;
    for (final t in widget.targets) {
      ok = await audio.playAndWait(t.referenceAudioUrl, soundEnabled: sound);
      if (!ok || !mounted) break;
    }
    if (mounted) {
      setState(() => _playing = false);
      if (!ok && sound) showMessage(context, 'This audio could not be played.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sound = ref.watch(settingsProvider).sound;
    final enabled = _available && sound;
    final color = _playing ? BoloColors.deepOrange : BoloColors.blue;
    return Semantics(
      button: true, enabled: enabled,
      label: enabled ? widget.label : 'Audio not available yet',
      child: GestureDetector(
        onTap: enabled ? _play : () => showMessage(context, sound ? 'Reference audio for this word has not been added yet.' : 'Sound is turned off in Settings.'),
        child: Opacity(
          opacity: enabled ? 1 : .55,
          child: BoloCard(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, color: enabled ? color : Colors.grey), child: Icon(enabled ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: Colors.white)),
              const SizedBox(width: 10),
              Text(enabled ? (_playing ? 'Playing...' : widget.label) : 'Audio coming soon', style: BoloText.body(15, color: BoloColors.blue, weight: FontWeight.w700)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Selectable picture tile used in every receptive activity.
class PictureTile extends StatelessWidget {
  const PictureTile({super.key, required this.target, required this.onTap, this.state = TileState.normal, this.badge, this.size = 110, this.dimmed = false});
  final VocabularyTarget target;
  final VoidCallback? onTap;
  final TileState state;
  final String? badge;
  final double size;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final border = switch (state) {
      TileState.correct => BoloColors.green,
      TileState.wrong => BoloColors.orange,
      TileState.selected => BoloColors.blue,
      TileState.normal => Colors.transparent,
    };
    return Semantics(
      button: true,
      selected: state == TileState.selected,
      label: '${target.englishWord}, ${target.urduWord}',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: state == TileState.selected ? 1.05 : 1,
          duration: const Duration(milliseconds: 160),
          child: Opacity(
            opacity: dimmed ? .35 : 1,
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: border, width: 4), boxShadow: const [BoxShadow(color: BoloColors.shadowTeal, offset: Offset(0, 4))]),
                child: TargetPicture(target, size: size),
              ),
              if (badge != null)
                Positioned(top: -6, right: -6, child: CircleAvatar(radius: 14, backgroundColor: BoloColors.blue, child: Text(badge!, style: BoloText.body(14, color: Colors.white, weight: FontWeight.w700)))),
            ]),
          ),
        ),
      ),
    );
  }
}

enum TileState { normal, selected, correct, wrong }

/// Feedback banner shown after a round is answered. Gentle wording only.
class RoundFeedbackBar extends StatelessWidget {
  const RoundFeedbackBar({super.key, required this.good, required this.onNext, this.nextLabel = 'Next'});
  final bool good;
  final VoidCallback onNext;
  final String nextLabel;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 450),
        curve: Curves.elasticOut,
        builder: (_, v, child) => Transform.scale(scale: v.clamp(0.0, 1.2), child: child),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(good ? Icons.auto_awesome_rounded : Icons.favorite_rounded, color: good ? BoloColors.yellow : BoloColors.orange, size: 30),
            const SizedBox(width: 8),
            Text(good ? 'Bohat Khoob!' : 'Great Try!', style: BoloText.display(26, color: good ? BoloColors.darkGreen : BoloColors.deepOrange)),
          ]),
          const SizedBox(height: 10),
          BoloButton(label: nextLabel, onPressed: onNext),
        ]),
      );
}

/// Short one-shot sparkle burst for celebrations.
class SparkleBurst extends StatefulWidget {
  const SparkleBurst({super.key, this.size = 160});
  final double size;
  @override
  State<SparkleBurst> createState() => _SparkleBurstState();
}

class _SparkleBurstState extends State<SparkleBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: SizedBox(
          width: widget.size, height: widget.size,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => CustomPaint(painter: _SparklePainter(_c.value)),
          ),
        ),
      );
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final colors = [BoloColors.yellow, BoloColors.orange, BoloColors.purple, BoloColors.blue, BoloColors.green];
    for (var i = 0; i < 12; i++) {
      final a = i / 12 * 2 * pi;
      final r = Curves.easeOut.transform(t) * size.width * .48;
      final p = c + Offset(cos(a), sin(a)) * r;
      canvas.drawCircle(p, (1 - t) * 7 + 1, Paint()..color = colors[i % colors.length].withValues(alpha: 1 - t));
    }
  }

  @override
  bool shouldRepaint(covariant _SparklePainter old) => old.t != t;
}
