import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';

class ProfileTab extends ConsumerWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(activeChildProvider)!;
    final stats = ref.watch(statsProvider);
    final badges = ref.watch(earnedBadgesProvider);
    return SafeArea(
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Center(
          child: Container(
            width: 150, height: 150,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFFFF0B0), border: Border.all(color: Colors.white, width: 6), boxShadow: const [BoxShadow(color: BoloColors.shadowTeal, offset: Offset(0, 6))]),
            child: Padding(padding: const EdgeInsets.all(14), child: Mascot(child.avatar, size: 120)),
          ),
        ),
        const SizedBox(height: 14),
        Center(child: Text(child.name, style: BoloText.display(34, color: BoloColors.darkBlue))),
        Center(child: Text('Age ${child.age} · Level ${child.level}', style: BoloText.body(15, color: BoloColors.mutedText))),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: _Stat(Icons.star_rounded, BoloColors.yellow, '${child.totalStars}', 'Stars')),
          const SizedBox(width: 10),
          Expanded(child: _Stat(Icons.check_circle_rounded, BoloColors.darkGreen, '${stats?.completedSessions ?? 0}', 'Activities')),
          const SizedBox(width: 10),
          Expanded(child: _Stat(Icons.workspace_premium_rounded, BoloColors.purple, '${badges.length}', 'Badges')),
        ]),
        const SizedBox(height: 22),
        BoloButton.white('Settings', () => context.push(R.settings), icon: Icons.settings_rounded),
        const SizedBox(height: 14),
        BoloButton.blue('Parent Mode', () => context.push(R.parentGate), icon: Icons.lock_rounded),
        const SizedBox(height: 14),
        BoloButton.white('Switch mode', () => context.go(R.mode), icon: Icons.swap_horiz_rounded),
        const SizedBox(height: 10),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.color, this.value, this.label);
  final IconData icon;
  final Color color;
  final String value, label;
  @override
  Widget build(BuildContext context) => BoloCard(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(children: [
          Icon(icon, color: color, size: 30),
          Text(value, style: BoloText.display(24, color: BoloColors.blue)),
          Text(label, style: BoloText.body(12, color: BoloColors.mutedText)),
        ]),
      );
}
