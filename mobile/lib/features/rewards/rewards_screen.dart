import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/utils/adaptive_fallback.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';

/// Awards tab: stars, badges (earned and locked), daily goal, streak, completed activities.
class RewardsScreen extends ConsumerWidget {
  const RewardsScreen({super.key});

  static const _icons = {
    'first_steps': Icons.directions_walk_rounded,
    'good_listener': Icons.hearing_rounded,
    'memory_star': Icons.psychology_rounded,
    'speaking_star': Icons.mic_rounded,
    'super_learner': Icons.school_rounded,
    'bolo_champion': Icons.emoji_events_rounded,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(activeChildProvider)!;
    final stats = ref.watch(statsProvider);
    final earned = ref.watch(earnedBadgesProvider);
    final today = stats?.todaySessions ?? 0;
    return SafeArea(
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 20), children: [
        Text('Awards', style: BoloText.display(32, color: BoloColors.darkBlue)),
        const SizedBox(height: 12),
        BoloCard(
          child: Row(children: [
            const Icon(Icons.star_rounded, size: 56, color: BoloColors.yellow),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${child.totalStars} stars', style: BoloText.display(30, color: BoloColors.deepOrange)),
              Text('You earn stars for trying, not just for perfect answers!', style: BoloText.body(12.5, color: BoloColors.mutedText)),
            ])),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: _Tile(Icons.flag_rounded, BoloColors.green, '$today / ${child.dailyGoal}', 'Daily goal')),
          const SizedBox(width: 10),
          Expanded(child: _Tile(Icons.local_fire_department_rounded, BoloColors.deepOrange, '${stats?.streakDays ?? 0}', 'Day streak')),
          const SizedBox(width: 10),
          Expanded(child: _Tile(Icons.check_circle_rounded, BoloColors.blue, '${stats?.completedSessions ?? 0}', 'Completed')),
        ]),
        const SizedBox(height: 20),
        Text('Badges', style: BoloText.display(22, color: BoloColors.brownText)),
        const SizedBox(height: 8),
        GridView.count(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.05,
          children: [
            for (final id in BadgeRules.names.keys)
              _BadgeCard(icon: _icons[id]!, name: BadgeRules.names[id]!, hint: BadgeRules.descriptions[id]!, earned: earned.contains(id)),
          ],
        ),
      ]),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.icon, this.color, this.value, this.label);
  final IconData icon;
  final Color color;
  final String value, label;
  @override
  Widget build(BuildContext context) => BoloCard(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(children: [
          Icon(icon, color: color, size: 28),
          Text(value, style: BoloText.display(20, color: BoloColors.blue)),
          Text(label, style: BoloText.body(11.5, color: BoloColors.mutedText)),
        ]),
      );
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({required this.icon, required this.name, required this.hint, required this.earned});
  final IconData icon;
  final String name, hint;
  final bool earned;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$name badge, ${earned ? 'earned' : 'locked'}. $hint',
        child: BoloCard(
          color: earned ? Colors.white : const Color(0xFFDDF6F9),
          padding: const EdgeInsets.all(12),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(shape: BoxShape.circle, color: earned ? BoloColors.yellow : const Color(0xFFB8DDE2)),
              child: Icon(earned ? icon : Icons.lock_rounded, color: Colors.white, size: 30),
            ),
            const SizedBox(height: 8),
            Text(name, textAlign: TextAlign.center, style: BoloText.display(15, color: earned ? BoloColors.darkText : BoloColors.mutedText)),
            Text(hint, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: BoloText.body(11, color: BoloColors.mutedText)),
          ]),
        ),
      );
}
