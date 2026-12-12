import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/activity_engine.dart';
import '../../models/activity_model.dart';
import '../../models/session_model.dart';
import '../../models/vocabulary_model.dart';
import '../../providers/providers.dart';
import '../../services/recording_service.dart';
import '../../shared/components/activity_common.dart';
import '../../shared/widgets/bolo_widgets.dart';
import '../basket_activity/basket_round.dart';
import '../expressive_activities/speaking_round.dart';
import '../memory_activity/memory_round.dart';
import '../receptive_activities/listen_pick_round.dart';
import '../sequencing_activity/sequencing_round.dart';

/// Runs one activity session: generates rounds from the content library (difficulty changes the
/// real content), collects outcomes, saves them (backend first, Firestore fallback) and shows feedback.
class ActivityRunner extends ConsumerStatefulWidget {
  const ActivityRunner({super.key, required this.launch});
  final ActivityLaunch launch;

  @override
  ConsumerState<ActivityRunner> createState() => _ActivityRunnerState();
}

class _ActivityRunnerState extends ConsumerState<ActivityRunner> {
  static const _uuid = Uuid();
  final _clock = Stopwatch()..start();

  List<Object>? _rounds; // receptive rounds
  List<VocabularyTarget>? _targets; // expressive targets
  int _index = 0;
  int _attempt = 1;
  int _generation = 0; // bumps on restart so round widgets reset
  final _outcomes = <TargetOutcome>[];
  final _roundDetails = <Map<String, dynamic>>[];
  bool _saving = false;

  ActivityType get _type => widget.launch.activity;

  void _prepare(ActivityEngine engine) {
    final l = widget.launch;
    if (_type.isExpressive) {
      _targets = engine.speakingTargets(_type, l.difficulty, categoryId: l.categoryId, explicitIds: l.targetIds);
      return;
    }
    _rounds = List.generate(ActivityEngine.roundsPerSession, (_) {
      return switch (_type) {
        ActivityType.listenPick => engine.listenPick(l.difficulty, categoryId: l.categoryId),
        ActivityType.basket => engine.basket(l.difficulty, categoryId: l.categoryId),
        ActivityType.memory => engine.memory(l.difficulty, categoryId: l.categoryId),
        _ => engine.sequencing(l.difficulty, categoryId: l.categoryId),
      };
    });
  }

  int get _total => _type.isExpressive ? (_targets?.length ?? 1) : (_rounds?.length ?? 1);

  Future<void> _confirmExit() async {
    final started = _index > 0 || _outcomes.isNotEmpty;
    if (!started || _type.isExpressive) {
      if (mounted) context.pop();
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Stop this activity?', style: BoloText.display(22)),
        content: Text("Your answers in this activity won't be saved.", style: BoloText.body(15)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep playing')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Stop')),
        ],
      ),
    );
    if (leave == true && mounted) context.pop();
  }

  // ---------------- receptive ----------------
  void _onRoundDone(RoundResult r) {
    _outcomes.addAll(r.perTarget.entries.map((e) => TargetOutcome(targetId: e.key, correct: e.value)));
    _roundDetails.add(r.details);
    if (_index + 1 < _total) {
      setState(() => _index++);
    } else {
      _finishReceptive();
    }
  }

  Future<void> _finishReceptive() async {
    final child = ref.read(activeChildProvider)!;
    final session = ActivitySession(
      sessionId: _uuid.v4(),
      childId: child.childId,
      activity: _type,
      difficulty: widget.launch.difficulty,
      outcomes: List.of(_outcomes),
      completed: true,
      durationMs: _clock.elapsedMilliseconds,
      createdAt: DateTime.now(),
      stageId: widget.launch.stageId,
      starsAwarded: starsFor(_type, completed: true),
      details: {'rounds': _roundDetails, 'category': widget.launch.categoryId},
    );
    final action = await _saveAndShow(session);
    if (!mounted) return;
    if (action == 'retry') {
      _restart();
    } else {
      context.pop();
    }
  }

  void _restart() {
    final engine = ref.read(activityEngineProvider);
    if (engine == null) return;
    setState(() {
      _outcomes.clear();
      _roundDetails.clear();
      _index = 0;
      _generation++;
      _clock..reset()..start();
      _prepare(engine);
    });
  }

  // ---------------- expressive ----------------
  Future<void> _onCheck(String path, int recordingMs) async {
    final child = ref.read(activeChildProvider)!;
    final target = _targets![_index];
    final api = ref.read(apiServiceProvider);
    SpeechAnalysis analysis;
    try {
      analysis = await api.analyzeSpeech(filePath: path, targetId: target.targetId, childId: child.childId, retainAudio: child.datasetConsent);
    } on AppException catch (e) {
      // Honest fallback: no transcription is invented when the server cannot be used.
      analysis = SpeechAnalysis.unavailable(targetId: target.targetId, targetWord: target.urduWord, reason: e.message);
    }
    await RecordingService.discard(path); // raw audio is never kept on the device
    final session = ActivitySession(
      sessionId: _uuid.v4(),
      childId: child.childId,
      activity: _type,
      difficulty: widget.launch.difficulty,
      outcomes: [TargetOutcome(targetId: target.targetId, correct: analysis.status.evidence, recognitionStatus: analysis.status.id, transcription: analysis.rawTranscription)],
      completed: true,
      durationMs: _clock.elapsedMilliseconds,
      createdAt: DateTime.now(),
      attemptNumber: _attempt,
      recordingDurationMs: recordingMs,
      modelName: analysis.modelName,
      stageId: widget.launch.stageId,
      starsAwarded: starsFor(_type, completed: true),
      details: {
        'confidence': analysis.confidence,
        'audio_quality': analysis.audioQuality,
        'local_fallback': analysis.isLocalFallback,
        'audio_retained': analysis.audioRetained,
      },
    );
    _clock..reset()..start();
    final action = await _saveAndShow(session, analysis: analysis, target: target);
    if (!mounted) return;
    if (action == 'home') {
      context.pop();
    } else if (action == 'retry') {
      setState(() => _attempt++);
    } else if (_index + 1 < _total) {
      setState(() {
        _index++;
        _attempt = 1;
      });
    } else {
      final child2 = ref.read(activeChildProvider);
      final stage = widget.launch.stageId;
      final user = ref.read(authServiceProvider).currentUser;
      if (stage != null && child2 != null && user != null) {
        await ref.read(firebaseServiceProvider).markStageCompleted(user.uid, child2.childId, stage);
      }
      if (mounted) context.pop();
    }
  }

  // ---------------- saving + feedback ----------------
  Future<String?> _saveAndShow(ActivitySession session, {SpeechAnalysis? analysis, VocabularyTarget? target}) async {
    if (_saving) return null;
    setState(() => _saving = true);
    final user = ref.read(authServiceProvider).currentUser;
    if (user == null) return null;
    try {
      final history = ref.read(sessionsProvider).valueOrNull ?? const <ActivitySession>[];
      final outcome = await ref.read(progressServiceProvider).submit(parentUid: user.uid, session: session, history: history);
      if (!_type.isExpressive && widget.launch.stageId != null) {
        await ref.read(firebaseServiceProvider).markStageCompleted(user.uid, session.childId, widget.launch.stageId!);
      }
      ref.read(lastResultProvider.notifier).state = ActivityResult(session: session, outcome: outcome, analysis: analysis, target: target, launchTitle: _type.title);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, e is AppException ? e.message : 'We could not save this result. Please check your connection.');
      }
      return null;
    }
    if (!mounted) return null;
    setState(() => _saving = false);
    return context.push<String>(R.feedback);
  }

  @override
  Widget build(BuildContext context) {
    final engine = ref.watch(activityEngineProvider);
    final child = ref.watch(activeChildProvider);
    if (engine == null || child == null) {
      return const Scaffold(backgroundColor: BoloColors.mint, body: Center(child: CircularProgressIndicator()));
    }
    if (_rounds == null && _targets == null) _prepare(engine);

    if (_type.isExpressive && (_targets == null || _targets!.isEmpty)) return _emptyContent();
    if (!_type.isExpressive && (_rounds == null || _rounds!.isEmpty)) return _emptyContent();

    final progress = _index / _total;
    return Scaffold(
      backgroundColor: BoloColors.mint,
      body: SafeArea(
        child: Stack(children: [
          Column(children: [
            ActivityHeader(progress: progress + (_saving ? 1 / _total : 0), onBack: _confirmExit, close: !_type.isExpressive, stars: child.totalStars),
            Expanded(child: _body(engine)),
          ]),
          if (_saving) Positioned.fill(child: Container(color: Colors.white54, child: const Center(child: CircularProgressIndicator()))),
        ]),
      ),
    );
  }

  Widget _body(ActivityEngine engine) {
    final key = ValueKey('$_generation-$_index-$_attempt');
    if (_type.isExpressive) {
      return SpeakingRoundView(key: key, target: _targets![_index], activity: _type, attemptNumber: _attempt, onCheck: _onCheck);
    }
    final round = _rounds![_index];
    switch (_type) {
      case ActivityType.listenPick:
        return ListenPickRoundView(key: key, round: round as ListenPickRound, onDone: _onRoundDone, mascot: _type.mascot);
      case ActivityType.basket:
        return BasketRoundView(key: key, round: round as BasketRound, engine: engine, onDone: _onRoundDone, mascot: _type.mascot);
      case ActivityType.memory:
        return MemoryRoundView(key: key, round: round as MemoryRound, onDone: _onRoundDone, mascot: _type.mascot);
      default:
        return SequencingRoundView(key: key, round: round as SequencingRound, onDone: _onRoundDone, mascot: _type.mascot);
    }
  }

  Widget _emptyContent() => Scaffold(
        backgroundColor: BoloColors.mint,
        appBar: AppBar(leading: BackButton(onPressed: () => context.pop())),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Mascot('turtle', size: 120),
              const SizedBox(height: 12),
              Text('No words available yet', style: BoloText.display(24)),
              const SizedBox(height: 8),
              Text('This activity needs more vocabulary in the content library. A grown-up can add words in content_library.json.', textAlign: TextAlign.center, style: BoloText.body(14, color: BoloColors.mutedText)),
            ]),
          ),
        ),
      );
}
