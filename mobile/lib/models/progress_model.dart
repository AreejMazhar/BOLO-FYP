import 'activity_model.dart';
import 'session_model.dart';
import 'vocabulary_model.dart';

class AdaptiveState {
  const AdaptiveState({
    required this.targetId,
    required this.pKnown,
    required this.observations,
    required this.correctObservations,
    required this.mastered,
    required this.recommendation,
    required this.message,
    required this.engine,
  });

  final String targetId;
  final double pKnown;
  final int observations;
  final int correctObservations;
  final bool mastered;
  final String recommendation; // repeat | progress | needs_more_data
  final String message;
  final String engine; // "pyBKT" or "fallback-rule-based (not BKT)"

  bool get isFallback => engine.contains('fallback');

  Map<String, dynamic> toMap() => {
        'target_id': targetId,
        'p_known': pKnown,
        'observations': observations,
        'correct_observations': correctObservations,
        'mastered': mastered,
        'recommendation': recommendation,
        'message': message,
        'engine': engine,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      };

  factory AdaptiveState.fromMap(Map<String, dynamic> m) => AdaptiveState(
        targetId: m['target_id'] as String,
        pKnown: ((m['p_known'] ?? 0) as num).toDouble(),
        observations: ((m['observations'] ?? 0) as num).toInt(),
        correctObservations: ((m['correct_observations'] ?? 0) as num).toInt(),
        mastered: (m['mastered'] ?? false) as bool,
        recommendation: (m['recommendation'] ?? 'needs_more_data') as String,
        message: (m['message'] ?? '') as String,
        engine: (m['engine'] ?? 'unknown') as String,
      );
}

class CategoryProgress {
  const CategoryProgress({required this.category, required this.practised, required this.total});
  final ContentCategory category;
  final int practised;
  final int total;
  bool get hasContent => category.isActive && total > 0;
  double? get fraction => hasContent ? practised / total : null;
}

class TargetHistory {
  int attempts = 0;
  int evidence = 0;
  int correct = 0;
  DateTime? last;
}

/// All dashboard numbers are derived from stored ActivitySession records - nothing hardcoded.
class ProgressStats {
  ProgressStats._({
    required this.totalSessions,
    required this.completedSessions,
    required this.totalPracticeMs,
    required this.weeklyPracticeMs,
    required this.weeklySessionsByDay,
    required this.weeklyMinutesByDay,
    required this.speakingAttempts,
    required this.receptiveSessions,
    required this.receptiveEvidence,
    required this.receptiveCorrect,
    required this.expressiveSessions,
    required this.expressiveEvidence,
    required this.expressiveCorrect,
    required this.categories,
    required this.targets,
    required this.todaySessions,
    required this.streakDays,
  });

  final int totalSessions;
  final int completedSessions;
  final int totalPracticeMs;
  final int weeklyPracticeMs;
  final List<int> weeklySessionsByDay; // Mon..Sun of the current week
  final List<double> weeklyMinutesByDay;
  final int speakingAttempts;
  final int receptiveSessions;
  final int receptiveEvidence;
  final int receptiveCorrect;
  final int expressiveSessions;
  final int expressiveEvidence;
  final int expressiveCorrect;
  final List<CategoryProgress> categories;
  final Map<String, TargetHistory> targets;
  final int todaySessions;
  final int streakDays;

  static ProgressStats compute(List<ActivitySession> sessions, ContentLibrary content, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final byDay = List<int>.filled(7, 0);
    final minutesByDay = List<double>.filled(7, 0);
    var weeklyMs = 0, totalMs = 0, completed = 0, speaking = 0, todayCount = 0;
    var rS = 0, rE = 0, rC = 0, eS = 0, eE = 0, eC = 0;
    final targets = <String, TargetHistory>{};
    final activeDays = <DateTime>{};

    for (final s in sessions) {
      final local = s.createdAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      activeDays.add(day);
      totalMs += s.durationMs;
      if (s.completed) completed++;
      if (s.activity.isExpressive) {
        speaking++;
        eS++;
        eE += s.evidenceCount;
        eC += s.correctCount;
      } else {
        rS++;
        rE += s.evidenceCount;
        rC += s.correctCount;
      }
      if (!day.isBefore(weekStart)) {
        final idx = day.difference(weekStart).inDays;
        if (idx >= 0 && idx < 7) {
          byDay[idx]++;
          minutesByDay[idx] += s.durationMs / 60000.0;
          weeklyMs += s.durationMs;
        }
      }
      if (day == today) todayCount++;
      for (final o in s.outcomes) {
        final h = targets.putIfAbsent(o.targetId, TargetHistory.new);
        h.attempts++;
        if (o.correct != null) {
          h.evidence++;
          if (o.correct!) h.correct++;
        }
        if (h.last == null || local.isAfter(h.last!)) h.last = local;
      }
    }

    var streak = 0;
    var cursor = activeDays.contains(today) ? today : today.subtract(const Duration(days: 1));
    while (activeDays.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    final cats = content.categories.map((c) {
      final ids = content.activeTargets.where((t) => t.categoryId == c.categoryId).map((t) => t.targetId).toList();
      final practised = ids.where((id) => (targets[id]?.attempts ?? 0) > 0).length;
      return CategoryProgress(category: c, practised: practised, total: c.isActive ? ids.length : 0);
    }).toList();

    return ProgressStats._(
      totalSessions: sessions.length,
      completedSessions: completed,
      totalPracticeMs: totalMs,
      weeklyPracticeMs: weeklyMs,
      weeklySessionsByDay: byDay,
      weeklyMinutesByDay: minutesByDay,
      speakingAttempts: speaking,
      receptiveSessions: rS,
      receptiveEvidence: rE,
      receptiveCorrect: rC,
      expressiveSessions: eS,
      expressiveEvidence: eE,
      expressiveCorrect: eC,
      categories: cats,
      targets: targets,
      todaySessions: todayCount,
      streakDays: streak,
    );
  }

  static String formatDuration(int ms) {
    final mins = (ms / 60000).round();
    if (mins < 60) return '${mins}m';
    return '${mins ~/ 60}h ${mins % 60}m';
  }
}

/// Stage unlocking for the learning path, derived from stored completions.
class PathState {
  const PathState(this.completed);
  final Set<String> completed;

  bool isCompleted(StageDef s) => completed.contains(s.id);
  bool isUnlocked(int index) => index == 0 || completed.contains(learningPath[index - 1].id);
  int get currentIndex {
    for (var i = 0; i < learningPath.length; i++) {
      if (!completed.contains(learningPath[i].id)) return i;
    }
    return learningPath.length - 1;
  }
}
