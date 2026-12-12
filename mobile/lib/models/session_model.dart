import 'activity_model.dart';

enum RecognitionStatus {
  recognizedTarget('recognized_target', 'Target recognised'),
  differentWord('different_word', 'Different word recognised'),
  emptyTranscription('empty_transcription', 'No transcription'),
  inconclusive('inconclusive', 'Inconclusive (low confidence)'),
  processingFailed('processing_failed', 'Processing failed'),
  modelUnavailable('model_unavailable', 'Recognition unavailable'),
  notSubmitted('not_submitted', 'Not submitted for recognition');

  const RecognitionStatus(this.id, this.label);
  final String id;
  final String label;

  static RecognitionStatus fromId(String? id) =>
      RecognitionStatus.values.firstWhere((s) => s.id == id, orElse: () => RecognitionStatus.notSubmitted);

  /// Only clear outcomes are evidence for adaptive learning; the rest are ignored (null).
  bool? get evidence => switch (this) {
        RecognitionStatus.recognizedTarget => true,
        RecognitionStatus.differentWord => false,
        _ => null,
      };
}

class TargetOutcome {
  const TargetOutcome({required this.targetId, this.correct, this.recognitionStatus, this.transcription});
  final String targetId;
  final bool? correct;
  final String? recognitionStatus;
  final String? transcription;

  Map<String, dynamic> toMap() => {
        'target_id': targetId,
        'correct': correct,
        'recognition_status': recognitionStatus,
        'transcription': transcription,
      };

  factory TargetOutcome.fromMap(Map<String, dynamic> m) => TargetOutcome(
        targetId: m['target_id'] as String,
        correct: m['correct'] as bool?,
        recognitionStatus: m['recognition_status'] as String?,
        transcription: m['transcription'] as String?,
      );
}

class ActivitySession {
  ActivitySession({
    required this.sessionId,
    required this.childId,
    required this.activity,
    required this.difficulty,
    required this.outcomes,
    required this.completed,
    required this.durationMs,
    required this.createdAt,
    this.attemptNumber = 1,
    this.recordingDurationMs,
    this.modelName,
    this.stageId,
    this.starsAwarded = 0,
    this.details = const {},
  });

  final String sessionId;
  final String childId;
  final ActivityType activity;
  final Difficulty difficulty;
  final List<TargetOutcome> outcomes;
  final bool completed;
  final int durationMs;
  final DateTime createdAt;
  final int attemptNumber;
  final int? recordingDurationMs;
  final String? modelName;
  final String? stageId;
  final int starsAwarded;
  final Map<String, dynamic> details;

  int get evidenceCount => outcomes.where((o) => o.correct != null).length;
  int get correctCount => outcomes.where((o) => o.correct == true).length;

  Map<String, dynamic> toApiJson() => {
        'attempt_id': sessionId,
        'child_id': childId,
        'activity_type': activity.id,
        'difficulty': difficulty.id,
        'outcomes': outcomes.map((o) => o.toMap()).toList(),
        'completed': completed,
        'duration_ms': durationMs,
        'attempt_number': attemptNumber,
        'recording_duration_ms': recordingDurationMs,
        'model_name': modelName,
        'details': {...details, if (stageId != null) 'stage_id': stageId},
      };

  /// Same field names as the backend writes, so both paths produce identical documents.
  Map<String, dynamic> toFirestore({required String source}) => {
        ...toApiJson(),
        'sessionId': sessionId,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'starsAwarded': starsAwarded,
        'source': source,
      };

  factory ActivitySession.fromMap(Map<String, dynamic> m) {
    final details = Map<String, dynamic>.from((m['details'] ?? const {}) as Map);
    return ActivitySession(
      sessionId: (m['sessionId'] ?? m['attempt_id']) as String,
      childId: m['child_id'] as String,
      activity: ActivityType.fromId(m['activity_type'] as String),
      difficulty: Difficulty.fromId(m['difficulty'] as String?),
      outcomes: ((m['outcomes'] ?? const []) as List).map((e) => TargetOutcome.fromMap(Map<String, dynamic>.from(e as Map))).toList(),
      completed: (m['completed'] ?? false) as bool,
      durationMs: ((m['duration_ms'] ?? 0) as num).toInt(),
      createdAt: DateTime.tryParse((m['createdAt'] ?? '').toString())?.toLocal() ?? DateTime.now(),
      attemptNumber: ((m['attempt_number'] ?? 1) as num).toInt(),
      recordingDurationMs: (m['recording_duration_ms'] as num?)?.toInt(),
      modelName: m['model_name'] as String?,
      stageId: details['stage_id'] as String?,
      starsAwarded: ((m['starsAwarded'] ?? 0) as num).toInt(),
      details: details,
    );
  }
}

/// Response of POST /api/v1/speech/analyze.
class SpeechAnalysis {
  SpeechAnalysis({
    required this.targetId,
    required this.targetWord,
    required this.status,
    required this.modelName,
    required this.childMessage,
    required this.childMessageUrdu,
    required this.parentSummary,
    required this.recommendation,
    this.rawTranscription,
    this.confidence,
    this.exploratorySimilarity,
    this.audioQuality,
    this.audioIssues = const [],
    this.processedDurationSeconds,
    this.audioRetained = false,
    this.isLocalFallback = false,
  });

  final String targetId;
  final String targetWord;
  final RecognitionStatus status;
  final String modelName;
  final String childMessage;
  final String childMessageUrdu;
  final String parentSummary;
  final String recommendation;
  final String? rawTranscription;
  final double? confidence;
  final double? exploratorySimilarity;
  final String? audioQuality;
  final List<String> audioIssues;
  final double? processedDurationSeconds;
  final bool audioRetained;

  /// True when the app produced this result itself because the server was unreachable.
  /// Such results never contain a transcription.
  final bool isLocalFallback;

  factory SpeechAnalysis.fromJson(Map<String, dynamic> j) {
    final audio = j['audio'] == null ? null : Map<String, dynamic>.from(j['audio'] as Map);
    return SpeechAnalysis(
      targetId: j['target_id'] as String,
      targetWord: j['target_word'] as String,
      status: RecognitionStatus.fromId(j['status'] as String?),
      modelName: (j['model_name'] ?? 'unknown') as String,
      childMessage: j['child_message'] as String,
      childMessageUrdu: (j['child_message_urdu'] ?? '') as String,
      parentSummary: j['parent_summary'] as String,
      recommendation: j['recommendation'] as String,
      rawTranscription: j['raw_transcription'] as String?,
      confidence: (j['confidence'] as num?)?.toDouble(),
      exploratorySimilarity: (j['exploratory_similarity'] as num?)?.toDouble(),
      audioQuality: audio?['quality'] as String?,
      audioIssues: audio == null ? const [] : List<String>.from((audio['issues'] ?? const []) as List),
      processedDurationSeconds: (audio?['processed_duration_seconds'] as num?)?.toDouble(),
      audioRetained: (j['audio_retained'] ?? false) as bool,
    );
  }

  factory SpeechAnalysis.unavailable({required String targetId, required String targetWord, required String reason}) =>
      SpeechAnalysis(
        targetId: targetId,
        targetWord: targetWord,
        status: RecognitionStatus.modelUnavailable,
        modelName: 'none (server unreachable)',
        childMessage: 'Great Try!',
        childMessageUrdu: 'بہت اچھی کوشش!',
        parentSummary: 'Speech recognition was not available: $reason. The attempt is saved as practice only.',
        recommendation: 'Play the reference audio together and try again later when online.',
        isLocalFallback: true,
      );
}
