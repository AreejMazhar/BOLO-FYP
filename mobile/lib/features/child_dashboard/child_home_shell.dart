import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../models/activity_model.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';
import '../activities/activities_screen.dart';
import '../rewards/rewards_screen.dart';
import 'journey_tab.dart';
import 'profile_tab.dart';

/// Child Mode shell: Home (journey) / Activities / Rewards / Profile.
class ChildHomeShell extends ConsumerStatefulWidget {
  const ChildHomeShell({super.key, this.initialTab = 0});
  final int initialTab;
  @override
  ConsumerState<ChildHomeShell> createState() => _ChildHomeShellState();
}

class _ChildHomeShellState extends ConsumerState<ChildHomeShell> {
  late int _tab = widget.initialTab.clamp(0, 3);

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(activeChildProvider);
    if (child == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final pages = [
      const JourneyTab(),
      const ActivitiesScreen(),
      const RewardsScreen(),
      const ProfileTab(),
    ];
    return Scaffold(
      backgroundColor: BoloColors.mint,
      body: IndexedStack(index: _tab, children: pages),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: BoloCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            radius: 24,
            child: Row(children: [
              _nav(0, Icons.map_rounded, 'Home'),
              _nav(1, Icons.extension_rounded, 'Activities'),
              _nav(2, Icons.emoji_events_rounded, 'Rewards'),
              _nav(3, Icons.person_rounded, 'Profile'),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _nav(int i, IconData icon, String label) {
    final sel = _tab == i;
    return Expanded(
      child: Semantics(
        button: true, selected: sel, label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _tab = i),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 28, color: sel ? BoloColors.green.withValues(alpha: 1) : BoloColors.darkTurquoise),
              const SizedBox(height: 2),
              Text(label, style: BoloText.body(11.5, color: sel ? BoloColors.darkText : BoloColors.mutedText, weight: FontWeight.w600)),
              const SizedBox(height: 3),
              AnimatedContainer(duration: const Duration(milliseconds: 200), height: 3, width: sel ? 26 : 0, decoration: BoxDecoration(color: BoloColors.deepOrange, borderRadius: BorderRadius.circular(3))),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Starts an activity. The Home journey and the Activities tab both use this.
void launchActivity(BuildContext context, ActivityLaunch launch) => context.push(R.activity, extra: launch);
