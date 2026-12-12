import 'dart:math';

import '../../models/activity_model.dart';
import '../../models/vocabulary_model.dart';

/// Pure, UI-free activity generation and scoring. Difficulty changes the actual content.
class ActivityEngine {
  ActivityEngine(this.content, {Random? random}) : _rng = random ?? Random();

  final ContentLibrary content;
  final Random _rng;

  static const roundsPerSession = 3;

  List<VocabularyTarget> _pool(String activityId, String? categoryId) {
    var pool = content.forActivity(activityId, categoryId: categoryId);
    if (pool.length < 6) pool = content.forActivity(activityId); // widen if a category is small
    return pool;
  }

  List<T> _pick<T>(List<T> from, int n, {Iterable<T> exclude = const []}) {
    final candidates = from.where((e) => !exclude.contains(e)).toList()..shuffle(_rng);
    return candidates.take(n).toList();
  }

  // ---------------- Listen and Pick ----------------
  ListenPickRound listenPick(Difficulty d, {String? categoryId, VocabularyTarget? forced}) {
    final pool = _pool(ActivityType.listenPick.id, categoryId);
    switch (d) {
      case Difficulty.beginner:
      case Difficulty.intermediate:
        final target = forced ?? _pick(pool, 1).first;
        final optionCount = d == Difficulty.beginner ? 2 : 4;
        final options = [target, ..._pick(pool, optionCount - 1, exclude: [target])]..shuffle(_rng);
        return ListenPickRound(sequence: [target], options: options);
      case Difficulty.advanced:
        final seq = forced != null ? [forced, ..._pick(pool, 1, exclude: [forced])] : _pick(pool, 2);
        final options = [...seq, ..._pick(pool, 2, exclude: seq)]..shuffle(_rng);
        return ListenPickRound(sequence: seq, options: options);
    }
  }

  // ---------------- Basket ----------------
  BasketRound basket(Difficulty d, {String? categoryId}) {
    final pool = _pool(ActivityType.basket.id, categoryId);
    final (items, choices) = switch (d) {
      Difficulty.beginner => (1, 3),
      Difficulty.intermediate => (2, 4 + _rng.nextInt(3)), // 4-6
      Difficulty.advanced => (3, 6),
    };
    final required = _pick(pool, items);
    final options = [...required, ..._pick(pool, choices - items, exclude: required)]..shuffle(_rng);
    return BasketRound(required: required, options: options, ordered: d == Difficulty.advanced);
  }

  // ---------------- Memory ----------------
  MemoryRound memory(Difficulty d, {String? categoryId}) {
    final pool = _pool(ActivityType.memory.id, categoryId);
    final n = switch (d) { Difficulty.beginner => 1, Difficulty.intermediate => 2, Difficulty.advanced => 3 };
    final seq = _pick(pool, n);
    final options = [...seq, ..._pick(pool, n + 1, exclude: seq)]..shuffle(_rng);
    return MemoryRound(sequence: seq, options: options, ordered: d == Difficulty.advanced);
  }

  // ---------------- Sequencing ----------------
  SequencingRound sequencing(Difficulty d, {String? categoryId}) {
    final pool = _pool(ActivityType.sequencing.id, categoryId);
    final wanted = switch (d) { Difficulty.beginner => 2, Difficulty.intermediate => 3, Difficulty.advanced => 4 };
    final n = min(wanted, pool.length);
    final seq = _pick(pool, n);
    var shuffled = [...seq]..shuffle(_rng);
    var guard = 0;
    while (_sameOrder(shuffled, seq) && n > 1 && guard++ < 10) {
      shuffled.shuffle(_rng);
    }
    return SequencingRound(sequence: seq, shuffled: shuffled);
  }

  // ---------------- Expressive ----------------
  /// Beginner uses level-1 words; advanced prefers longer (level-2) words.
  List<VocabularyTarget> speakingTargets(ActivityType a, Difficulty d, {String? categoryId, List<String>? explicitIds}) {
    if (explicitIds != null && explicitIds.isNotEmpty) {
      final list = explicitIds.map(content.byId).whereType<VocabularyTarget>().where((t) => t.isActive).toList();
      if (list.isNotEmpty) return list.take(roundsPerSession).toList();
    }
    final pool = _pool(a.id, categoryId);
    final preferred = switch (d) {
      Difficulty.beginner => pool.where((t) => t.difficultyLevel <= 1).toList(),
      Difficulty.intermediate => pool,
      Difficulty.advanced => pool.where((t) => t.difficultyLevel >= 2).toList(),
    };
    final source = preferred.length >= roundsPerSession ? preferred : pool;
    final count = d == Difficulty.advanced ? 4 : roundsPerSession;
    return _pick(source, min(count, source.length));
  }

  static bool _sameOrder(List<VocabularyTarget> a, List<VocabularyTarget> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i].targetId != b[i].targetId) return false;
    }
    return true;
  }

  // ---------------- Instructions ----------------
  String basketInstructionUrdu(BasketRound r) {
    final words = r.required.map((t) => t.urduWord).toList();
    if (r.ordered) {
      final buf = StringBuffer('پہلے ${words.first}');
      for (final w in words.skip(1)) {
        buf.write('، پھر $w');
      }
      buf.write(' ٹوکری میں رکھو');
      return buf.toString();
    }
    return '${words.join(' اور ')} ٹوکری میں رکھو';
  }

  static String basketInstructionEnglish(BasketRound r) {
    final words = r.required.map((t) => t.englishWord.toLowerCase()).toList();
    if (r.ordered) return 'First put the ${words.join(', then the ')} in the basket.';
    if (words.length == 1) return 'Put the ${words.first} in the basket.';
    return 'Put the ${words.sublist(0, words.length - 1).join(', the ')} and the ${words.last} in the basket.';
  }
}

class ListenPickRound {
  ListenPickRound({required this.sequence, required this.options});
  final List<VocabularyTarget> sequence; // 1 word, or 2 in order (advanced)
  final List<VocabularyTarget> options;
  bool get ordered => sequence.length > 1;

  /// Per-target correctness for the child's ordered picks.
  Map<String, bool> evaluate(List<VocabularyTarget> picks) => {
        for (var i = 0; i < sequence.length; i++)
          sequence[i].targetId: i < picks.length && picks[i].targetId == sequence[i].targetId,
      };
}

class BasketRound {
  BasketRound({required this.required, required this.options, required this.ordered});
  final List<VocabularyTarget> required;
  final List<VocabularyTarget> options;
  final bool ordered;

  /// Selection accuracy: required items present (and in order when ordered), no extras.
  BasketScore scoreSelection(List<VocabularyTarget> basket) {
    final ids = basket.map((t) => t.targetId).toList();
    final perTarget = <String, bool>{};
    for (var i = 0; i < required.length; i++) {
      final id = required[i].targetId;
      perTarget[id] = ordered ? (i < ids.length && ids[i] == id) : ids.contains(id);
    }
    final extras = ids.where((id) => !required.any((r) => r.targetId == id)).length;
    final correct = perTarget.values.where((v) => v).length;
    return BasketScore(perTarget: perTarget, extras: extras, accuracy: correct / required.length * (extras == 0 ? 1 : 0.5));
  }

  /// Recall compares against what the child actually put in the basket.
  BasketScore scoreRecall(List<VocabularyTarget> placed, List<VocabularyTarget> recalled) {
    final placedIds = placed.map((t) => t.targetId).toSet();
    final recalledIds = recalled.map((t) => t.targetId).toSet();
    final perTarget = {for (final id in placedIds) id: recalledIds.contains(id)};
    final extras = recalledIds.difference(placedIds).length;
    final correct = perTarget.values.where((v) => v).length;
    final acc = placedIds.isEmpty ? 0.0 : correct / placedIds.length * (extras == 0 ? 1 : 0.5);
    return BasketScore(perTarget: perTarget, extras: extras, accuracy: acc);
  }
}

class BasketScore {
  BasketScore({required this.perTarget, required this.extras, required this.accuracy});
  final Map<String, bool> perTarget;
  final int extras;
  final double accuracy;
  bool get perfect => extras == 0 && perTarget.values.every((v) => v);
}

class MemoryRound {
  MemoryRound({required this.sequence, required this.options, required this.ordered});
  final List<VocabularyTarget> sequence;
  final List<VocabularyTarget> options;
  final bool ordered;

  Map<String, bool> evaluate(List<VocabularyTarget> answers) {
    final ids = answers.map((t) => t.targetId).toList();
    return {
      for (var i = 0; i < sequence.length; i++)
        sequence[i].targetId: ordered ? (i < ids.length && ids[i] == sequence[i].targetId) : ids.contains(sequence[i].targetId),
    };
  }
}

class SequencingRound {
  SequencingRound({required this.sequence, required this.shuffled});
  final List<VocabularyTarget> sequence;
  final List<VocabularyTarget> shuffled;

  Map<String, bool> evaluate(List<VocabularyTarget> arranged) => {
        for (var i = 0; i < sequence.length; i++)
          sequence[i].targetId: i < arranged.length && arranged[i].targetId == sequence[i].targetId,
      };
}

/// Participation-based stars, identical to backend rewards_service.stars_for.
int starsFor(ActivityType a, {required bool completed}) {
  final base = a == ActivityType.listenPick ? 1 : 2;
  return base + (completed ? 1 : 0);
}
