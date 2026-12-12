import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:bolo/core/utils/activity_engine.dart';
import 'package:bolo/models/activity_model.dart';
import 'package:bolo/models/vocabulary_model.dart';
import 'package:flutter_test/flutter_test.dart';

ContentLibrary loadLib() => ContentLibrary.fromJson(jsonDecode(File('assets/content/content_library.json').readAsStringSync()) as Map<String, dynamic>);

void main() {
  final lib = loadLib();
  ActivityEngine engine() => ActivityEngine(lib, random: Random(3));

  test('content library has the 20 prototype words, 9 categories, 4 active', () {
    expect(lib.targets.length, 20);
    expect(lib.targets.map((t) => t.targetId).toSet().length, 20);
    expect(lib.categories.length, 9);
    expect(lib.activeCategories.length, 4);
    expect(lib.byId('food_03')!.urduWord, 'سیب');
    expect(lib.byId('food_03')!.hasReferenceAudio, isFalse); // no fabricated media
    expect(lib.instructionWords.containsKey('three'), isTrue);
  });

  test('remote records merge over bundled content (future vocabulary needs only data)', () {
    final extra = VocabularyTarget.fromMap({
      'targetId': 'num_01', 'categoryId': 'numbers', 'englishWord': 'One', 'urduWord': 'ایک', 'isActive': true,
      'supportedActivityTypes': ['guided_speech'], 'difficultyLevel': 1,
    });
    final merged = lib.mergedWith(targets: [extra]);
    expect(merged.targets.length, 21);
    expect(merged.byId('num_01')!.hasImage, isFalse);
  });

  test('listen & pick difficulty changes option count and sequence length', () {
    final b = engine().listenPick(Difficulty.beginner);
    final i = engine().listenPick(Difficulty.intermediate);
    final a = engine().listenPick(Difficulty.advanced);
    expect(b.options.length, 2);
    expect(i.options.length, 4);
    expect(a.sequence.length, 2);
    expect(a.ordered, isTrue);
    expect(b.options.map((t) => t.targetId), contains(b.sequence.first.targetId));
  });

  test('listen & pick evaluation is order sensitive for advanced', () {
    final r = engine().listenPick(Difficulty.advanced);
    expect(r.evaluate(r.sequence).values.every((v) => v), isTrue);
    expect(r.evaluate(r.sequence.reversed.toList()).values.every((v) => v), isFalse);
  });

  test('basket rounds follow the difficulty spec', () {
    expect(engine().basket(Difficulty.beginner).required.length, 1);
    expect(engine().basket(Difficulty.beginner).options.length, 3);
    final mid = engine().basket(Difficulty.intermediate);
    expect(mid.required.length, 2);
    expect(mid.options.length, inInclusiveRange(4, 6));
    expect(engine().basket(Difficulty.advanced).required.length, 3);
  });

  test('basket scoring: selection and recall', () {
    final r = engine().basket(Difficulty.intermediate);
    final perfect = r.scoreSelection(r.required);
    expect(perfect.perfect, isTrue);
    final extra = r.options.firstWhere((o) => !r.required.contains(o));
    final withExtra = r.scoreSelection([...r.required, extra]);
    expect(withExtra.perfect, isFalse);
    expect(withExtra.extras, 1);
    expect(r.scoreSelection([r.required.first]).perTarget[r.required.last.targetId], isFalse);
    expect(r.scoreRecall(r.required, r.required).perfect, isTrue);
    expect(r.scoreRecall(r.required, [r.required.first]).perfect, isFalse);
  });

  test('basket instruction text uses the real words', () {
    final r = engine().basket(Difficulty.intermediate);
    expect(ActivityEngine.basketInstructionEnglish(r), contains(r.required.first.englishWord.toLowerCase()));
    expect(engine().basketInstructionUrdu(r), contains(r.required.first.urduWord));
  });

  test('memory and sequencing sizes by difficulty', () {
    expect(engine().memory(Difficulty.beginner).sequence.length, 1);
    expect(engine().memory(Difficulty.intermediate).sequence.length, 2);
    final adv = engine().memory(Difficulty.advanced);
    expect(adv.sequence.length, 3);
    expect(adv.evaluate(adv.sequence).values.every((v) => v), isTrue);
    expect(adv.evaluate(adv.sequence.reversed.toList())[adv.sequence.first.targetId], isFalse);
    expect(engine().sequencing(Difficulty.beginner).sequence.length, 2);
    expect(engine().sequencing(Difficulty.intermediate).sequence.length, 3);
    final s = engine().sequencing(Difficulty.advanced);
    expect(s.sequence.length, 4);
    expect(s.evaluate(s.sequence).values.every((v) => v), isTrue);
  });

  test('stars reward participation, not only perfection', () {
    expect(starsFor(ActivityType.listenPick, completed: true), 2);
    expect(starsFor(ActivityType.guidedSpeech, completed: true), 3);
    expect(starsFor(ActivityType.guidedSpeech, completed: false), 2);
  });

  test('speaking targets honour explicit adaptive recommendations', () {
    final t = engine().speakingTargets(ActivityType.guidedSpeech, Difficulty.beginner, explicitIds: ['ani_01', 'food_03']);
    expect(t.map((e) => e.targetId), ['ani_01', 'food_03']);
  });
}
