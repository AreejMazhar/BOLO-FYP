import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/activity_model.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';
import '../child_dashboard/child_home_shell.dart';

/// Activities tab: Receptive and Expressive areas, with a working Beginner/Intermediate/Advanced selector.
class ActivitiesScreen extends ConsumerStatefulWidget {
  const ActivitiesScreen({super.key});
  @override
  ConsumerState<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends ConsumerState<ActivitiesScreen> {
  Difficulty _difficulty = Difficulty.beginner;
  String? _categoryId; // null = all active categories

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(contentProvider).valueOrNull;
    final cats = lib?.activeCategories ?? const [];
    return SafeArea(
      child: ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 20), children: [
        Text('Activities', style: BoloText.display(32, color: BoloColors.darkBlue)),
        const SizedBox(height: 12),
        Text('Level', style: BoloText.body(14, color: BoloColors.mutedText, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        Row(children: [
          for (final d in Difficulty.values)
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _difficulty = d),
                child: Semantics(
                  button: true, selected: d == _difficulty, label: d.label,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: d == _difficulty ? BoloColors.blue : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [BoxShadow(color: d == _difficulty ? BoloColors.darkBlue : BoloColors.shadowTeal, offset: const Offset(0, 4))],
                    ),
                    child: Center(child: Text(d.label, style: BoloText.body(13, color: d == _difficulty ? Colors.white : BoloColors.blue, weight: FontWeight.w700))),
                  ),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        if (cats.length > 1)
          SizedBox(
            height: 40,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              _chip('All words', null),
              for (final c in cats) _chip(c.englishName, c.categoryId),
            ]),
          ),
        const SizedBox(height: 16),
        _section('Receptive: Listen and Understand', ActivityKind.receptive),
        const SizedBox(height: 16),
        _section('Expressive: Speak Urdu', ActivityKind.expressive),
      ]),
    );
  }

  Widget _chip(String label, String? id) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label, style: BoloText.body(13, weight: FontWeight.w600)),
          selected: _categoryId == id,
          onSelected: (_) => setState(() => _categoryId = id),
          selectedColor: BoloColors.lightMint,
          backgroundColor: Colors.white,
        ),
      );

  Widget _section(String title, ActivityKind kind) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: BoloText.display(19, color: BoloColors.brownText)),
        const SizedBox(height: 8),
        for (final a in ActivityType.values.where((a) => a.kind == kind))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: BoloCard(
              onTap: () => launchActivity(context, ActivityLaunch(activity: a, difficulty: _difficulty, categoryId: _categoryId)),
              child: Row(children: [
                Container(width: 58, height: 58, decoration: BoxDecoration(color: a.color, borderRadius: BorderRadius.circular(16)), child: Icon(a.icon, color: Colors.white, size: 32)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.title, style: BoloText.display(18, color: BoloColors.darkText)),
                  Text(a.subtitle, style: BoloText.body(12.5, color: BoloColors.mutedText)),
                ])),
                Mascot(a.mascot, size: 52),
              ]),
            ),
          ),
      ]);
}
