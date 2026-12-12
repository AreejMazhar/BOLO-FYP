import 'dart:convert';
import 'dart:io';

import 'package:bolo/core/utils/adaptive_fallback.dart';
import 'package:bolo/models/activity_model.dart';
import 'package:bolo/models/progress_model.dart';
import 'package:bolo/models/session_model.dart';
import 'package:bolo/models/vocabulary_model.dart';
import 'package:flutter_test/flutter_test.dart';

ActivitySession sess(String id, DateTime at, ActivityType a, List<TargetOutcome> o, {int ms = 60000}) => ActivitySession(
    sessionId: id, childId: 'c', activity: a, difficulty: Difficulty.beginner, outcomes: o, completed: true, durationMs: ms, createdAt: at);

void main() {
  final lib = ContentLibrary.fromJson(jsonDecode(File('assets/content/content_library.json').readAsStringSync()) as Map<String, dynamic>);
  final now = DateTime(2026, 12, 11, 12); // a Friday

  test('stats are computed from stored sessions only', () {
    expect(ProgressStats.compute([], lib, now: now).totalSessions, 0);
    final s = [
      sess('1', now, ActivityType.listenPick, [const TargetOutcome(targetId: 'food_03', correct: true)]),
      sess('2', now.subtract(const Duration(days: 1)), ActivityType.guidedSpeech, [const TargetOutcome(targetId: 'ani_01', correct: false, recognitionStatus: 'different_word')], ms: 120000),
      sess('3', now.subtract(const Duration(days: 2)), ActivityType.guidedSpeech, [const TargetOutcome(targetId: 'ani_01', correct: null, recognitionStatus: 'inconclusive')]),
    ];
    final st = ProgressStats.compute(s, lib, now: now);
    expect(st.totalSessions, 3);
    expect(st.speakingAttempts, 2);
    expect(st.expressiveEvidence, 1); // inconclusive is not evidence
    expect(st.streakDays, 3);
    expect(st.weeklySessionsByDay[4], 1); // Friday
    expect(st.weeklySessionsByDay[3], 1);
    expect(st.todaySessions, 1);
  });

  test('empty categories show no progress, active ones count practised words', () {
    final st = ProgressStats.compute([sess('1', now, ActivityType.listenPick, [const TargetOutcome(targetId: 'food_03', correct: true)])], lib, now: now);
    final alphabets = st.categories.firstWhere((c) => c.category.categoryId == 'urdu_alphabets');
    expect(alphabets.fraction, isNull);
    final food = st.categories.firstWhere((c) => c.category.categoryId == 'food_drinks');
    expect(food.fraction, closeTo(0.2, 1e-9));
  });

  test('fallback adaptive state is labelled and needs data first', () {
    final one = [sess('1', now, ActivityType.listenPick, [const TargetOutcome(targetId: 'food_03', correct: true)])];
    final s1 = AdaptiveFallback.state('food_03', one);
    expect(s1.recommendation, 'needs_more_data');
    expect(s1.isFallback, isTrue);
    final many = [for (var i = 0; i < 6; i++) sess('$i', now.add(Duration(minutes: i)), ActivityType.listenPick, [const TargetOutcome(targetId: 'food_03', correct: true)])];
    expect(AdaptiveFallback.state('food_03', many).recommendation, 'progress');
    final bad = [for (var i = 0; i < 4; i++) sess('$i', now.add(Duration(minutes: i)), ActivityType.listenPick, [const TargetOutcome(targetId: 'food_03', correct: false)])];
    expect(AdaptiveFallback.state('food_03', bad).recommendation, 'repeat');
  });

  test('badge rules', () {
    final five = [for (var i = 0; i < 5; i++) sess('$i', now, ActivityType.basket, [const TargetOutcome(targetId: 'obj_01', correct: true)])];
    expect(BadgeRules.earned(five, 10), containsAll(['first_steps', 'good_listener']));
    expect(BadgeRules.earned(five, 100), contains('bolo_champion'));
    expect(BadgeRules.earned([], 0), isEmpty);
  });



}
