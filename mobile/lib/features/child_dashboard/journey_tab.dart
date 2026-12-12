import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../models/activity_model.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';
import 'child_home_shell.dart';

/// Illustrated learning path (Figma "Child Homescreen"). Stage state comes from the child's
/// stored completions. Stages are navigation only; which words appear is driven by content + BKT.
class JourneyTab extends ConsumerWidget {
  const JourneyTab({super.key});

  static const _rowH = 128.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(activeChildProvider)!;
    final path = ref.watch(pathStateProvider);
    final stats = ref.watch(statsProvider);
    final adaptive = ref.watch(adaptiveProvider).valueOrNull ?? const [];
    final current = path.currentIndex;
    final goal = child.dailyGoal;
    final today = stats?.todaySessions ?? 0;

    return Stack(children: [
      Positioned.fill(child: Container(color: BoloColors.jungleDark)),
      Positioned.fill(child: CustomPaint(painter: _JunglePainter())),
      SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(children: [
              Expanded(child: StarsChip(icon: Icons.star_rounded, iconColor: BoloColors.yellow, value: '${child.totalStars}')),
              const SizedBox(width: 10),
              Expanded(child: StarsChip(icon: Icons.verified_rounded, iconColor: BoloColors.orange, value: 'Lv ${child.level}')),
              const SizedBox(width: 10),
              Expanded(child: StarsChip(icon: Icons.local_fire_department_rounded, iconColor: BoloColors.deepOrange, value: '${stats?.streakDays ?? 0}')),
            ]),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: BoloCard(
              padding: const EdgeInsets.all(12),
              radius: 18,
              child: Row(children: [
                Mascot(child.avatar, size: 52),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Salaam, ${child.name}!', style: BoloText.display(18, color: BoloColors.darkText)),
                    Text(today >= goal ? 'Daily goal done. Wonderful!' : 'Today: $today of $goal activities', style: BoloText.body(12.5, color: BoloColors.mutedText)),
                    const SizedBox(height: 6),
                    ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: (today / goal).clamp(0.0, 1.0), minHeight: 8, backgroundColor: BoloColors.lightMint, color: BoloColors.green)),
                  ]),
                ),
              ]),
            ),
          ),
          Expanded(
            child: ListView(
              reverse: true,
              padding: const EdgeInsets.fromLTRB(0, 16, 0, 24),
              children: [
                SizedBox(
                  height: _rowH * learningPath.length + 40,
                  child: LayoutBuilder(builder: (context, c) {
                    final w = c.maxWidth;
                    Offset pos(int i) {
                      // stage 0 at the bottom, zig-zagging upwards
                      final y = (_rowH * (learningPath.length - i)) - 40;
                      final x = w / 2 + sin(i * 1.25) * (w * .28);
                      return Offset(x, y);
                    }

                    return Stack(clipBehavior: Clip.none, children: [
                      Positioned.fill(child: CustomPaint(painter: _RoadPainter([for (var i = 0; i < learningPath.length; i++) pos(i)]))),
                      for (var i = 0; i < learningPath.length; i++)
                        Positioned(
                          left: pos(i).dx - 52,
                          top: pos(i).dy - 52,
                          width: 104,
                          child: _StageNode(
                            index: i,
                            stage: learningPath[i],
                            completed: path.isCompleted(learningPath[i]),
                            unlocked: path.isUnlocked(i),
                            isCurrent: i == current,
                            onTap: () => _open(context, i, adaptive.where((a) => a.recommendation == 'repeat').map((a) => a.targetId).toList(), ref),
                          ),
                        ),
                    ]);
                  }),
                ),
              ],
            ),
          ),
        ]),
      ),
    ]);
  }

  void _open(BuildContext context, int i, List<String> repeatIds, WidgetRef ref) {
    final path = ref.read(pathStateProvider);
    final s = learningPath[i];
    if (!path.isUnlocked(i)) {
      showMessage(context, 'Finish "${learningPath[i - 1].title}" to unlock this stage.');
      return;
    }
    List<String>? targets;
    if (s.useRecommendations && repeatIds.isNotEmpty) targets = repeatIds.take(3).toList();
    launchActivity(context, ActivityLaunch(activity: s.activity, difficulty: s.difficulty, categoryId: s.categoryId, stageId: s.id, targetIds: targets));
  }
}

class _StageNode extends StatelessWidget {
  const _StageNode({required this.index, required this.stage, required this.completed, required this.unlocked, required this.isCurrent, required this.onTap});
  final int index;
  final StageDef stage;
  final bool completed, unlocked, isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color face = completed ? BoloColors.yellow : (unlocked ? const Color(0xFFB5F0F7) : const Color(0xFFDDF6F9));
    final Color lip = completed ? const Color(0xFFEAA512) : (unlocked ? BoloColors.shadowTeal : const Color(0xFF9ED6DC));
    final icon = completed ? Icons.check_rounded : (unlocked ? Icons.star_rounded : Icons.lock_rounded);
    final iconColor = completed ? Colors.white : (unlocked ? Colors.white : const Color(0xFF8DBBC1));
    return Semantics(
      button: true,
      label: '${stage.title}, ${completed ? 'completed' : unlocked ? 'available' : 'locked'}',
      child: GestureDetector(
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 70, height: 70,
            decoration: BoxDecoration(
              shape: BoxShape.circle, color: face,
              border: Border.all(color: isCurrent ? BoloColors.orange : Colors.white, width: 5),
              boxShadow: [BoxShadow(color: lip, offset: const Offset(0, 6)), if (isCurrent) BoxShadow(color: BoloColors.orange.withValues(alpha: .5), blurRadius: 18, spreadRadius: 3)],
            ),
            child: Icon(icon, size: 34, color: iconColor),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .92), borderRadius: BorderRadius.circular(10)),
            child: Text(stage.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: BoloText.body(11, color: BoloColors.darkText, weight: FontWeight.w600)),
          ),
        ]),
      ),
    );
  }
}

class _RoadPainter extends CustomPainter {
  _RoadPainter(this.points);
  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final p = Path()..moveTo(points.first.dx, points.first.dy + 80);
    p.lineTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      p.cubicTo(a.dx, (a.dy + b.dy) / 2, b.dx, (a.dy + b.dy) / 2, b.dx, b.dy);
    }
    canvas.drawPath(p, Paint()..color = const Color(0xFFE9B84A)..style = PaintingStyle.stroke..strokeWidth = 64..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
    canvas.drawPath(p, Paint()..color = BoloColors.path..style = PaintingStyle.stroke..strokeWidth = 56..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(covariant _RoadPainter old) => old.points != points;
}

class _JunglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final light = Paint()..color = BoloColors.jungleLight;
    final orange = Paint()..color = const Color(0xFFF39A55);
    canvas.drawCircle(Offset(size.width * .1, size.height * .25), size.width * .55, light);
    canvas.drawCircle(Offset(size.width * .95, size.height * .55), size.width * .5, orange);
    canvas.drawCircle(Offset(size.width * .1, size.height * .8), size.width * .45, light);
    canvas.drawCircle(Offset(size.width * .9, size.height * .95), size.width * .4, Paint()..color = const Color(0xFF5BC5F0));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
