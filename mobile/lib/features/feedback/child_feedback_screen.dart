import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/utils/adaptive_fallback.dart';
import '../../models/session_model.dart';
import '../../providers/providers.dart';
import '../../shared/components/activity_common.dart';
import '../../shared/widgets/bolo_widgets.dart';

/// Child-facing result (Figma "Activity Completed"). Positive wording only, no technical detail.
class ChildFeedbackScreen extends ConsumerStatefulWidget {
  const ChildFeedbackScreen({super.key});
  @override
  ConsumerState<ChildFeedbackScreen> createState() => _ChildFeedbackScreenState();
}

class _ChildFeedbackScreenState extends ConsumerState<ChildFeedbackScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = ref.watch(lastResultProvider);
    final child = ref.watch(activeChildProvider);
    if (result == null || child == null) {
      return Scaffold(body: Center(child: BoloButton.blue('Back', () => context.pop('home'))));
    }
    final analysis = result.analysis;
    final session = result.session;
    final earned = result.outcome.starsAwarded;
    final speaking = analysis != null;
    final headline = speaking ? analysis.childMessage : (session.correctCount == session.evidenceCount ? 'Bohat Khoob!' : 'Great Try!');
    final urdu = speaking ? analysis.childMessageUrdu : (session.correctCount == session.evidenceCount ? 'بہت خوب!' : 'بہت اچھی کوشش!');
    final lit = earned.clamp(0, 3);
    final mascot = ['deer', 'panda', 'lion', 'zebra', 'monkey', 'giraffe'][Random(session.createdAt.millisecond).nextInt(6)];
    final badges = result.outcome.newBadges.where((b) => BadgeRules.names.containsKey(b)).toList();
    final retryLabel = speaking ? 'Try again' : 'Play again';

    return Scaffold(
      backgroundColor: BoloColors.mint,
      body: SafeArea(
        child: Stack(children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < 3; i++)
                  ScaleTransition(
                    scale: CurvedAnimation(parent: _c, curve: Interval(i * .2, .6 + i * .2, curve: Curves.elasticOut)),
                    child: Icon(Icons.star_rounded, size: i == 1 ? 84 : 62, color: i < max(lit, 1) ? (i == 1 ? BoloColors.deepOrange : BoloColors.yellow) : const Color(0xFFB8DDE2)),
                  ),
              ]),
              const SizedBox(height: 6),
              Text(speaking ? 'GOOD TRYING!' : 'ACTIVITY COMPLETED', style: BoloText.body(22, color: BoloColors.blue, weight: FontWeight.w500)),
              UrduText(urdu, size: 30, color: BoloColors.deepOrange),
              Text(headline, style: BoloText.display(32, color: BoloColors.darkBlue)),
              const SizedBox(height: 14),
              BoloCard(
                radius: 18,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('YOU EARNED', style: BoloText.body(11.5, color: BoloColors.deepOrange, weight: FontWeight.w700)),
                  Row(children: [
                    const Icon(Icons.star_rounded, color: BoloColors.yellow, size: 28),
                    const SizedBox(width: 4),
                    Text(result.outcome.duplicate ? 'already counted' : '+$earned', style: BoloText.display(20, color: BoloColors.blue)),
                    Text(result.outcome.duplicate ? '' : ' stars', style: BoloText.body(12, color: BoloColors.mutedText)),
                  ]),
                  Text('${child.totalStars} total', style: BoloText.body(13, color: BoloColors.mutedText, weight: FontWeight.w600)),
                ]),
              ),
              const SizedBox(height: 8),
              Stack(alignment: Alignment.center, children: [
                Mascot(mascot, size: 220),
                const Positioned(top: 0, child: SparkleBurst(size: 260)),
              ]),
              if (badges.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: BoloCard(
                    color: const Color(0xFFFFF6C9),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.emoji_events_rounded, color: BoloColors.deepOrange),
                      const SizedBox(width: 8),
                      Flexible(child: Text('New badge: ${badges.map((b) => BadgeRules.names[b]).join(', ')}!', style: BoloText.display(16, color: BoloColors.brownText))),
                    ]),
                  ),
                ),
              Row(children: [
                Expanded(child: BoloButton(label: retryLabel, icon: Icons.replay_rounded, onPressed: () => context.pop('retry'))),
                const SizedBox(width: 14),
                Expanded(child: BoloButton(label: 'Continue', icon: Icons.chevron_right_rounded, onPressed: () => context.pop('continue'))),
              ]),
              const SizedBox(height: 14),
              BoloButton.white('Return to Home', () => context.pop('home'), icon: Icons.home_rounded),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: () => context.push(R.parentGate, extra: R.parentFeedback),
                icon: const Icon(Icons.lock_rounded, size: 18, color: BoloColors.mutedText),
                label: Text('Grown-up view', style: BoloText.body(13, color: BoloColors.mutedText, weight: FontWeight.w600)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
