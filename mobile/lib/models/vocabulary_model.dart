/// Content library models. Adding vocabulary means adding records (bundled JSON or the
/// Firestore `vocabularyTargets` collection) - never changing activity code.
class ContentCategory {
  const ContentCategory({
    required this.categoryId,
    required this.englishName,
    required this.urduName,
    required this.isActive,
    required this.sortOrder,
  });

  final String categoryId;
  final String englishName;
  final String urduName;
  final bool isActive;
  final int sortOrder;

  factory ContentCategory.fromMap(Map<String, dynamic> m) => ContentCategory(
        categoryId: m['categoryId'] as String,
        englishName: m['englishName'] as String,
        urduName: (m['urduName'] ?? '') as String,
        isActive: (m['isActive'] ?? false) as bool,
        sortOrder: (m['sortOrder'] ?? 99) as int,
      );
}

class VocabularyTarget {
  const VocabularyTarget({
    required this.targetId,
    required this.categoryId,
    required this.englishWord,
    required this.urduWord,
    required this.romanUrdu,
    required this.displayImage,
    required this.referenceAudioUrl,
    required this.alternativeAudioUrls,
    required this.supportedActivityTypes,
    required this.difficultyLevel,
    required this.instructionMetadata,
    required this.isActive,
    required this.contentStatus,
  });

  final String targetId;
  final String categoryId;
  final String englishWord;
  final String urduWord;
  final String romanUrdu;
  final String? displayImage;
  final String? referenceAudioUrl;
  final List<String> alternativeAudioUrls;
  final List<String> supportedActivityTypes;
  final int difficultyLevel;
  final Map<String, dynamic> instructionMetadata;
  final bool isActive;
  final String contentStatus;

  bool get hasImage => displayImage != null && displayImage!.isNotEmpty;
  bool get hasReferenceAudio => referenceAudioUrl != null && referenceAudioUrl!.isNotEmpty;
  bool supports(String activityId) => supportedActivityTypes.contains(activityId);
  bool get isCountable => instructionMetadata['countable'] == true;
  bool get isColour => instructionMetadata['isColour'] == true;

  factory VocabularyTarget.fromMap(Map<String, dynamic> m) => VocabularyTarget(
        targetId: m['targetId'] as String,
        categoryId: m['categoryId'] as String,
        englishWord: m['englishWord'] as String,
        urduWord: m['urduWord'] as String,
        romanUrdu: (m['romanUrdu'] ?? '') as String,
        displayImage: m['displayImage'] as String?,
        referenceAudioUrl: m['referenceAudioUrl'] as String?,
        alternativeAudioUrls: List<String>.from((m['alternativeAudioUrls'] ?? const []) as List),
        supportedActivityTypes: List<String>.from((m['supportedActivityTypes'] ?? const []) as List),
        difficultyLevel: (m['difficultyLevel'] ?? 1) as int,
        instructionMetadata: Map<String, dynamic>.from((m['instructionMetadata'] ?? const {}) as Map),
        isActive: (m['isActive'] ?? false) as bool,
        contentStatus: (m['contentStatus'] ?? 'awaiting_assets') as String,
      );
}

class InstructionWord {
  const InstructionWord(this.key, this.englishWord, this.urduWord);
  final String key;
  final String englishWord;
  final String urduWord;
}

class ContentLibrary {
  ContentLibrary({required this.categories, required this.targets, required this.instructionWords});

  final List<ContentCategory> categories;
  final List<VocabularyTarget> targets;
  final Map<String, InstructionWord> instructionWords;

  List<VocabularyTarget> get activeTargets => targets.where((t) => t.isActive).toList();

  List<ContentCategory> get activeCategories =>
      categories.where((c) => c.isActive && activeTargets.any((t) => t.categoryId == c.categoryId)).toList();

  VocabularyTarget? byId(String id) {
    for (final t in targets) {
      if (t.targetId == id) return t;
    }
    return null;
  }

  ContentCategory? category(String id) {
    for (final c in categories) {
      if (c.categoryId == id) return c;
    }
    return null;
  }

  List<VocabularyTarget> forActivity(String activityId, {String? categoryId}) => activeTargets
      .where((t) => t.supports(activityId) && (categoryId == null || t.categoryId == categoryId))
      .toList();

  factory ContentLibrary.fromJson(Map<String, dynamic> json) {
    final cats = (json['categories'] as List).map((e) => ContentCategory.fromMap(Map<String, dynamic>.from(e as Map))).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final targets = (json['targets'] as List).map((e) => VocabularyTarget.fromMap(Map<String, dynamic>.from(e as Map))).toList();
    final words = <String, InstructionWord>{};
    for (final w in (json['instructionVocabulary'] ?? const []) as List) {
      final m = Map<String, dynamic>.from(w as Map);
      words[m['key'] as String] = InstructionWord(m['key'] as String, m['englishWord'] as String, m['urduWord'] as String);
    }
    return ContentLibrary(categories: cats, targets: targets, instructionWords: words);
  }

  /// Merge remote records over bundled ones (remote wins by id). Lets new vocabulary arrive
  /// through Firestore without an app update.
  ContentLibrary mergedWith({List<ContentCategory> categories = const [], List<VocabularyTarget> targets = const []}) {
    final c = {for (final x in this.categories) x.categoryId: x};
    for (final x in categories) {
      c[x.categoryId] = x;
    }
    final t = {for (final x in this.targets) x.targetId: x};
    for (final x in targets) {
      t[x.targetId] = x;
    }
    final cats = c.values.toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return ContentLibrary(categories: cats, targets: t.values.toList(), instructionWords: instructionWords);
  }
}
