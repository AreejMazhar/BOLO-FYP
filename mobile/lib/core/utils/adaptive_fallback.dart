import 'dart:math';

import '../../models/progress_model.dart';
import '../../models/session_model.dart';

/// Rule-based estimate used ONLY when the backend (pyBKT) cannot be reached.
/// It is labelled as a fallback everywhere it is shown and is NOT Bayesian Knowledge Tracing.
class AdaptiveFallback {
  AdaptiveFallback._();
  static const engineLabel = 'fallback-rule-based (not BKT)';
  static const masteryThreshold = 0.85;
  static const minObservations = 3;
  static const prior = 0.2;

  static List<int> observations(List<ActivitySession> sessions, String targetId) {
    final sorted = [...sessions]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return [
      for (final s in sorted)
        for (final o in s.outcomes)
          if (o.targetId == targetId && o.correct != null) (o.correct! ? 1 : 0),
    ];
  }

  static double estimate(List<int> obs) {
    if (obs.isEmpty) return prior;
    final recent = obs.sublist(max(0, obs.length - 5));
    var num = 0.0, den = 0.0;
    for (var i = 0; i < recent.length; i++) {
      num += (i + 1) * recent[i];
      den += (i + 1);
    }
    return double.parse((0.15 + 0.8 * (num / den)).toStringAsFixed(4));
  }

  static AdaptiveState state(String targetId, List<ActivitySession> sessions) {
    final obs = observations(sessions, targetId);
    final p = estimate(obs);
    final correct = obs.where((o) => o == 1).length;
    if (obs.length < minObservations) {
      return AdaptiveState(targetId: targetId, pKnown: p, observations: obs.length, correctObservations: correct,
          mastered: false, recommendation: 'needs_more_data', message: 'Bolo needs a little more practice data for this word.', engine: engineLabel);
    }
    final mastered = p >= masteryThreshold;
    return AdaptiveState(
      targetId: targetId,
      pKnown: p,
      observations: obs.length,
      correctObservations: correct,
      mastered: mastered,
      recommendation: mastered ? 'progress' : 'repeat',
      message: mastered ? "Wonderful! You're ready for another word!" : "Let's practise this word once more!",
      engine: engineLabel,
    );
  }
}

/// Badge rules, identical to backend rewards_service.earned_badges.
class BadgeRules {
  BadgeRules._();
  static const names = {
    'first_steps': 'First Steps',
    'good_listener': 'Good Listener',
    'memory_star': 'Memory Star',
    'speaking_star': 'Speaking Star',
    'super_learner': 'Super Learner',
    'bolo_champion': 'Bolo Champion',
  };
  static const descriptions = {
    'first_steps': 'Finish your first activity',
    'good_listener': 'Finish 5 listening or basket games',
    'memory_star': 'Finish 5 memory or sequence games',
    'speaking_star': 'Do 10 speaking practices',
    'super_learner': 'Try 5 different kinds of activity',
    'bolo_champion': 'Collect 100 stars',
  };

  static Set<String> earned(List<ActivitySession> sessions, int totalStars) {
    final kinds = sessions.map((s) => s.activity.id).toList();
    final out = <String>{};
    if (sessions.isNotEmpty) out.add('first_steps');
    if (kinds.where((k) => k == 'listen_pick' || k == 'basket').length >= 5) out.add('good_listener');
    if (kinds.where((k) => k == 'memory' || k == 'sequencing').length >= 5) out.add('memory_star');
    if (sessions.where((s) => s.activity.isExpressive).length >= 10) out.add('speaking_star');
    if (kinds.toSet().length >= 5) out.add('super_learner');
    if (totalStars >= 100) out.add('bolo_champion');
    return out;
  }
}
