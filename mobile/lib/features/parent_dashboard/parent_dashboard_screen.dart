import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/utils/format.dart';
import '../../models/progress_model.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';
import 'child_management.dart';

/// Parent Mode overview. Every number here is computed from stored activity sessions.
class ParentDashboardScreen extends ConsumerWidget {
  const ParentDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(parentUnlockedProvider)) {
      return BoloScaffold(child: Center(child: BoloButton.blue('Parent gate required', () => context.go(R.mode))));
    }
    final child = ref.watch(activeChildProvider);
    final lib = ref.watch(contentProvider).valueOrNull;
    final stats = ref.watch(statsProvider);
    final sessions = ref.watch(sessionsProvider).valueOrNull ?? const [];
    final adaptive = ref.watch(adaptiveProvider).valueOrNull ?? const [];
    if (child == null || lib == null || stats == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final weekMinutes = stats.weeklyMinutesByDay.fold<double>(0, (a, b) => a + b);
    final activeCats = stats.categories.where((c) => c.hasContent).toList();
    final inactiveCount = stats.categories.length - activeCats.length;
    final speaking = sessions.reversed.where((s) => s.activity.isExpressive).take(5).toList();
    final targetRows = stats.targets.entries.toList()..sort((a, b) => b.value.attempts.compareTo(a.value.attempts));

    return BoloScaffold(
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('PARENT DASHBOARD', style: BoloText.body(12, color: BoloColors.deepOrange, weight: FontWeight.w700)),
              Text("${child.name}'s Progress", style: BoloText.display(26, color: BoloColors.brownText)),
            ]),
          ),
          RoundIconButton(icon: Icons.settings_rounded, onTap: () => context.push(R.settings), tooltip: 'Settings'),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => showChildManager(context),
            child: Container(width: 52, height: 52, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFFFE08A), border: Border.all(color: Colors.white, width: 3)), child: Padding(padding: const EdgeInsets.all(4), child: Mascot(child.avatar, size: 40))),
          ),
        ]),
        const SizedBox(height: 14),
        BoloCard(
          onTap: () => showChildManager(context),
          child: Row(children: [
            CircleAvatar(radius: 24, backgroundColor: BoloColors.purple, child: Text(child.name.isEmpty ? '?' : child.name[0].toUpperCase(), style: BoloText.display(24, color: Colors.white))),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(child.name, style: BoloText.display(24, color: BoloColors.brownText)),
              Text('Age ${child.age} · Level ${child.level}', style: BoloText.body(13, color: BoloColors.mutedText)),
            ])),
            Text('Manage', style: BoloText.body(13, color: BoloColors.blue, weight: FontWeight.w700)),
            const Icon(Icons.chevron_right_rounded, color: BoloColors.blue),
          ]),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.55,
          children: [
            _StatTile(Icons.menu_book_rounded, BoloColors.blue, '${stats.totalSessions}', 'Total practice sessions'),
            _StatTile(Icons.schedule_rounded, BoloColors.purple, ProgressStats.formatDuration(stats.totalPracticeMs), 'Total practice time'),
            _StatTile(Icons.star_rounded, BoloColors.orange, '${child.totalStars}', 'Stars earned'),
            _StatTile(Icons.check_rounded, BoloColors.green, '${stats.completedSessions}', 'Activities completed'),
          ],
        ),
        const SizedBox(height: 14),
        _Panel(
          title: 'Weekly practice',
          subtitle: '${weekMinutes.round()} minutes this week · ${stats.weeklySessionsByDay.fold<int>(0, (a, b) => a + b)} activities',
          child: SizedBox(height: 150, child: _WeekChart(values: stats.weeklyMinutesByDay, today: DateTime.now().weekday - 1)),
        ),
        const SizedBox(height: 14),
        _Panel(
          title: 'Receptive and expressive',
          subtitle: 'Share of clear answers that were correct',
          child: Column(children: [
            _PerfBar('Receptive (${stats.receptiveSessions} sessions)', stats.receptiveCorrect, stats.receptiveEvidence, BoloColors.blue),
            const SizedBox(height: 10),
            _PerfBar('Expressive (${stats.expressiveSessions} sessions)', stats.expressiveCorrect, stats.expressiveEvidence, BoloColors.orange),
            const SizedBox(height: 6),
            Text('Speaking attempts: ${stats.speakingAttempts}. Expressive results show how often the recognition model matched the target word; inconclusive or unavailable results are not counted.', style: BoloText.body(11.5, color: BoloColors.mutedText)),
          ]),
        ),
        const SizedBox(height: 14),
        _Panel(
          title: 'Category progress',
          subtitle: 'Words practised in each active category',
          child: Column(children: [
            if (activeCats.isEmpty) Text('No active content yet.', style: BoloText.body(13)),
            for (final c in activeCats) _CatBar(c),
            if (inactiveCount > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text('$inactiveCount more categories will appear once their vocabulary is added.', style: BoloText.body(11.5, color: BoloColors.mutedText))),
          ]),
        ),
        const SizedBox(height: 14),
        _Panel(
          title: 'Word practice history',
          subtitle: 'Clear results: target recognised / answered correctly',
          child: targetRows.isEmpty
              ? Text('No words practised yet.', style: BoloText.body(13))
              : Column(children: [
                  for (final e in targetRows.take(10))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        UrduText(lib.byId(e.key)?.urduWord ?? e.key, size: 22),
                        const SizedBox(width: 10),
                        Expanded(child: Text(lib.byId(e.key)?.englishWord ?? '', style: BoloText.body(13, color: BoloColors.mutedText))),
                        Text('${e.value.attempts} tries · ${e.value.correct}/${e.value.evidence}', style: BoloText.body(12.5, weight: FontWeight.w600)),
                      ]),
                    ),
                ]),
        ),
        const SizedBox(height: 14),
        _Panel(
          title: 'Adaptive recommendations',
          subtitle: adaptive.isEmpty ? '' : (adaptive.any((a) => a.isFallback) ? 'Includes rule-based fallback (not BKT)' : 'Bayesian Knowledge Tracing (pyBKT)'),
          child: adaptive.isEmpty
              ? Text('Bolo needs more practice data before it can suggest words.', style: BoloText.body(13))
              : Column(children: [
                  for (final a in adaptive)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        Icon(a.recommendation == 'progress' ? Icons.trending_up_rounded : a.recommendation == 'repeat' ? Icons.replay_rounded : Icons.hourglass_empty_rounded, color: a.recommendation == 'progress' ? BoloColors.darkGreen : BoloColors.orange),
                        const SizedBox(width: 8),
                        UrduText(lib.byId(a.targetId)?.urduWord ?? a.targetId, size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text(a.message, style: BoloText.body(12.5))),
                        Text('${a.correctObservations}/${a.observations}', style: BoloText.body(12, color: BoloColors.mutedText)),
                      ]),
                    ),
                  const SizedBox(height: 4),
                  Text('Practice suggestions only. They do not predict clinical speech ability.', style: BoloText.body(11, color: BoloColors.mutedText)),
                ]),
        ),
        const SizedBox(height: 14),
        _Panel(
          title: 'Recent speaking practice',
          subtitle: '',
          child: speaking.isEmpty
              ? Text('No speaking attempts yet.', style: BoloText.body(13))
              : Column(children: [
                  for (final s in speaking)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      onTap: () => context.push('/parent/session/${s.sessionId}'),
                      leading: UrduText(lib.byId(s.outcomes.first.targetId)?.urduWord ?? '', size: 24),
                      title: Text(describeResult(s), style: BoloText.body(13.5, weight: FontWeight.w600)),
                      subtitle: Text('${formatDateTime(s.createdAt)} · Attempt ${s.attemptNumber}', style: BoloText.body(12, color: BoloColors.mutedText)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                ]),
        ),
        const SizedBox(height: 16),
        BoloButton.blue('Activity history', () => context.push(R.history), icon: Icons.history_rounded),
        const SizedBox(height: 12),
        BoloButton(label: 'Download progress report', icon: Icons.picture_as_pdf_rounded, onPressed: () => _report(context, ref)),
        const SizedBox(height: 6),
        Text('Share the PDF with your child\'s speech-language therapist if you wish. Bolo has no therapist account.', textAlign: TextAlign.center, style: BoloText.body(11.5, color: BoloColors.mutedText)),
        const SizedBox(height: 12),
        BoloButton.white('Exit Parent Mode', () {
          ref.read(parentUnlockedProvider.notifier).state = false;
          context.go(R.mode);
        }, icon: Icons.logout_rounded),
      ]),
    );
  }

  Future<void> _report(BuildContext context, WidgetRef ref) async {
    final child = ref.read(activeChildProvider);
    final lib = ref.read(contentProvider).valueOrNull;
    final stats = ref.read(statsProvider);
    if (child == null || lib == null || stats == null) return;
    try {
      final svc = ref.read(reportServiceProvider);
      final bytes = await svc.progressReport(
        child: child,
        sessions: ref.read(sessionsProvider).valueOrNull ?? const [],
        stats: stats,
        lib: lib,
        adaptive: ref.read(adaptiveProvider).valueOrNull ?? const [],
        badges: ref.read(earnedBadgesProvider),
      );
      await svc.share(bytes, 'bolo_progress_${child.name}.pdf');
    } catch (_) {
      if (context.mounted) showMessage(context, 'The report could not be created. Check your connection (fonts download once) and try again.');
    }
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(this.icon, this.color, this.value, this.label);
  final IconData icon;
  final Color color;
  final String value, label;
  @override
  Widget build(BuildContext context) => BoloCard(
        lip: false,
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)), child: Icon(icon, color: Colors.white)),
          const SizedBox(width: 10),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: BoloText.display(24, color: BoloColors.brownText))),
            Text(label, maxLines: 2, style: BoloText.body(11, color: BoloColors.mutedText)),
          ])),
        ]),
      );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.subtitle, required this.child});
  final String title, subtitle;
  final Widget child;
  @override
  Widget build(BuildContext context) => BoloCard(
        lip: false,
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: BoloText.display(20, color: BoloColors.brownText)),
          if (subtitle.isNotEmpty) Text(subtitle, style: BoloText.body(12, color: BoloColors.mutedText)),
          const SizedBox(height: 12),
          child,
        ]),
      );
}

class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.values, required this.today});
  final List<double> values;
  final int today;
  @override
  Widget build(BuildContext context) {
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final maxV = values.fold<double>(0, (a, b) => a > b ? a : b);
    return BarChart(BarChartData(
      maxY: (maxV < 5 ? 5 : maxV * 1.2),
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, getTitlesWidget: (v, _) => Padding(padding: const EdgeInsets.only(top: 6), child: Text(days[v.toInt()], style: BoloText.body(10, color: BoloColors.mutedText))))),
      ),
      barTouchData: BarTouchData(touchTooltipData: BarTouchTooltipData(getTooltipItem: (g, _, r, __) => BarTooltipItem('${r.toY.toStringAsFixed(1)} min', BoloText.body(12, color: Colors.white)))),
      barGroups: [
        for (var i = 0; i < 7; i++)
          BarChartGroupData(x: i, barRods: [BarChartRodData(toY: values[i], width: 22, color: i == today ? BoloColors.deepOrange : BoloColors.blue, borderRadius: BorderRadius.circular(6))]),
      ],
    ));
  }
}

class _PerfBar extends StatelessWidget {
  const _PerfBar(this.label, this.correct, this.evidence, this.color);
  final String label;
  final int correct, evidence;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final pct = evidence == 0 ? null : correct / evidence;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label, style: BoloText.body(13, weight: FontWeight.w600)),
        Text(pct == null ? 'No clear results yet' : '${(pct * 100).round()}%  ($correct/$evidence)', style: BoloText.body(12, color: BoloColors.mutedText)),
      ]),
      const SizedBox(height: 4),
      ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: pct ?? 0, minHeight: 10, color: color, backgroundColor: const Color(0xFFE1EFEC))),
    ]);
  }
}

class _CatBar extends StatelessWidget {
  const _CatBar(this.c);
  final CategoryProgress c;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _PerfBar(c.category.englishName, c.practised, c.total, BoloColors.purple),
      );
}
