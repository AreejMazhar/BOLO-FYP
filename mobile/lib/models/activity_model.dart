import 'package:flutter/material.dart';

import '../app/theme.dart';

enum Difficulty {
  beginner('beginner', 'Beginner'),
  intermediate('intermediate', 'Intermediate'),
  advanced('advanced', 'Advanced');

  const Difficulty(this.id, this.label);
  final String id;
  final String label;

  static Difficulty fromId(String? id) =>
      Difficulty.values.firstWhere((d) => d.id == id, orElse: () => Difficulty.beginner);
}

enum ActivityKind { receptive, expressive }

enum ActivityType {
  listenPick('listen_pick', 'Listen and Pick', 'Listen, then find the right picture', ActivityKind.receptive, Icons.hearing_rounded, BoloColors.blue, 'giraffe'),
  basket('basket', 'Put It in the Basket', 'Follow the instruction and fill the basket', ActivityKind.receptive, Icons.shopping_basket_rounded, BoloColors.orange, 'monkey'),
  memory('memory', 'Memory Challenge', 'Listen, remember and pick the words', ActivityKind.receptive, Icons.psychology_rounded, BoloColors.purple, 'elephant'),
  sequencing('sequencing', 'Word Sequences', 'Put the pictures in the order you heard', ActivityKind.receptive, Icons.format_list_numbered_rounded, BoloColors.darkGreen, 'zebra'),
  guidedSpeech('guided_speech', 'Speaking Practice', 'Listen and say the Urdu word', ActivityKind.expressive, Icons.mic_rounded, BoloColors.orange, 'elephant'),
  pictureNaming('picture_naming', 'Picture Naming', 'What is in the picture? Say it!', ActivityKind.expressive, Icons.image_rounded, BoloColors.turquoise, 'monkey'),
  listenThenSay('listen_then_say', 'Listen, Then Say', 'Hear the word, then repeat it', ActivityKind.expressive, Icons.record_voice_over_rounded, BoloColors.purple, 'giraffe');

  const ActivityType(this.id, this.title, this.subtitle, this.kind, this.icon, this.color, this.mascot);
  final String id;
  final String title;
  final String subtitle;
  final ActivityKind kind;
  final IconData icon;
  final Color color;
  final String mascot;

  bool get isExpressive => kind == ActivityKind.expressive;

  static ActivityType fromId(String id) => ActivityType.values.firstWhere((a) => a.id == id);
}

/// Learning-path stages are navigation/gamification only. Which words a stage practises is
/// driven by the content library and the adaptive (BKT) recommendations.
class StageDef {
  const StageDef(this.id, this.title, this.activity, this.difficulty, {this.categoryId, this.useRecommendations = false});
  final String id;
  final String title;
  final ActivityType activity;
  final Difficulty difficulty;
  final String? categoryId;
  final bool useRecommendations;
}

const learningPath = <StageDef>[
  StageDef('stage_1', "Let's Listen", ActivityType.listenPick, Difficulty.beginner),
  StageDef('stage_2', 'My First Words', ActivityType.guidedSpeech, Difficulty.beginner, categoryId: 'everyday_things'),
  StageDef('stage_3', 'Animal Friends', ActivityType.pictureNaming, Difficulty.beginner, categoryId: 'animals_nature'),
  StageDef('stage_4', 'Everyday Things', ActivityType.basket, Difficulty.beginner, categoryId: 'everyday_things'),
  StageDef('stage_5', 'Food and Drinks', ActivityType.listenThenSay, Difficulty.beginner, categoryId: 'food_drinks'),
  StageDef('stage_6', 'Memory Challenge', ActivityType.memory, Difficulty.intermediate),
  StageDef('stage_7', 'Word Sequences', ActivityType.sequencing, Difficulty.intermediate),
  StageDef('stage_8', 'Speech Practice Star', ActivityType.guidedSpeech, Difficulty.intermediate, useRecommendations: true),
];

/// Everything an activity screen needs to start.
class ActivityLaunch {
  const ActivityLaunch({required this.activity, required this.difficulty, this.categoryId, this.stageId, this.targetIds});
  final ActivityType activity;
  final Difficulty difficulty;
  final String? categoryId;
  final String? stageId;
  final List<String>? targetIds; // explicit targets (e.g. adaptive recommendations)
}
