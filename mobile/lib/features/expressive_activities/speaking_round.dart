import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../app/theme.dart';
import '../../core/errors/app_exception.dart';
import '../../models/activity_model.dart';
import '../../models/vocabulary_model.dart';
import '../../providers/providers.dart';
import '../../services/audio_service.dart';
import '../../services/recording_service.dart';
import '../../shared/components/activity_common.dart';
import '../../shared/widgets/bolo_widgets.dart';

typedef CheckAttempt = Future<void> Function(String path, int durationMs);

enum _Phase { learn, idle, recording, recorded, checking }

/// One word of expressive practice (Guided Urdu Speech / Picture Naming / Listen, Then Say),
/// following the Figma "Audio Playback" and "Recording" screens.
class SpeakingRoundView extends ConsumerStatefulWidget {
  const SpeakingRoundView({super.key, required this.target, required this.activity, required this.attemptNumber, required this.onCheck});
  final VocabularyTarget target;
  final ActivityType activity;
  final int attemptNumber;
  final CheckAttempt onCheck;

  @override
  ConsumerState<SpeakingRoundView> createState() => _SpeakingRoundViewState();
}

class _SpeakingRoundViewState extends ConsumerState<SpeakingRoundView> {
  late _Phase _phase = widget.activity == ActivityType.pictureNaming || widget.attemptNumber > 1 ? _Phase.idle : _Phase.learn;
  bool _revealed = false; // listen-then-say: hide the word until the child has listened
  Timer? _tick;
  StreamSubscription<double>? _ampSub;
  final _bars = List<double>.filled(24, .08, growable: true);
  int _elapsedMs = 0;
  String? _path;
  bool _playingBack = false;
  String? _error;

  late final RecordingService _rec;
  late final AudioService _audioSvc;

  @override
  void initState() {
    super.initState();
    _rec = ref.read(recordingServiceProvider);
    _audioSvc = ref.read(audioServiceProvider);
    _revealed = widget.activity != ActivityType.listenThenSay || widget.attemptNumber > 1;
  }

  @override
  void dispose() {
    _tick?.cancel();
    _ampSub?.cancel();
    if (_phase == _Phase.recording) _rec.cancel();
    _audioSvc.stop();
    RecordingService.discard(_path);
    super.dispose();
  }

  String _fmt(int ms) {
    final s = (ms / 1000).floor();
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _playReference() async {
    final t = widget.target;
    final sound = ref.read(settingsProvider).sound;
    if (!t.hasReferenceAudio) {
      showMessage(context, 'Reference audio for this word has not been added yet.');
      return;
    }
    if (!sound) {
      showMessage(context, 'Sound is turned off in Settings.');
      return;
    }
    final ok = await ref.read(audioServiceProvider).playSource(t.referenceAudioUrl);
    if (!ok && mounted) showMessage(context, 'This audio could not be played.');
    if (ok && mounted) setState(() => _revealed = true);
  }

  Future<void> _startRecording() async {
    final rec = ref.read(recordingServiceProvider);
    setState(() => _error = null);
    final perm = await rec.ensurePermission();
    if (!mounted) return;
    if (perm != MicPermission.granted) {
      _showPermissionDialog(perm == MicPermission.permanentlyDenied);
      return;
    }
    try {
      await ref.read(audioServiceProvider).stop();
      await rec.start();
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
      return;
    }
    _elapsedMs = 0;
    for (var i = 0; i < _bars.length; i++) {
      _bars[i] = .08;
    }
    _ampSub = rec.amplitude().listen((a) {
      if (!mounted) return;
      setState(() {
        _bars.removeAt(0);
        _bars.add(a.clamp(.06, 1.0));
      });
    });
    _tick = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      setState(() => _elapsedMs += 200);
      if (_elapsedMs >= RecordingService.maxDuration.inMilliseconds) _stopRecording();
    });
    setState(() => _phase = _Phase.recording);
  }

  Future<void> _stopRecording() async {
    if (_phase != _Phase.recording) return;
    _tick?.cancel();
    await _ampSub?.cancel();
    try {
      final path = await ref.read(recordingServiceProvider).stop();
      if (!mounted) return;
      if (path == null || _elapsedMs < 500) {
        await RecordingService.discard(path);
        setState(() {
          _phase = _Phase.idle;
          _error = 'That was very short. Tap the microphone and try again.';
        });
        return;
      }
      setState(() {
        _path = path;
        _phase = _Phase.recorded;
      });
    } on AppException catch (e) {
      if (mounted) setState(() { _phase = _Phase.idle; _error = e.message; });
    }
  }

  Future<void> _togglePlayback() async {
    final audio = ref.read(audioServiceProvider);
    if (_playingBack) {
      await audio.stop();
      if (mounted) setState(() => _playingBack = false);
      return;
    }
    setState(() => _playingBack = true);
    // Playback of the child's own recording is not muted by the Sound setting: it is part of the task.
    final ok = await audio.playAndWait(_path);
    if (!mounted) return;
    setState(() => _playingBack = false);
    if (!ok) showMessage(context, 'The recording could not be played.');
  }

  Future<void> _tryAgain() async {
    await ref.read(audioServiceProvider).stop();
    await RecordingService.discard(_path);
    setState(() {
      _path = null;
      _playingBack = false;
      _phase = _Phase.idle;
      _error = null;
    });
  }

  Future<void> _check() async {
    final p = _path;
    if (p == null) return;
    setState(() => _phase = _Phase.checking);
    await widget.onCheck(p, _elapsedMs);
    if (mounted) {
      // Runner deleted the file; return to a fresh state if the screen is reused (retry).
      setState(() {
        _path = null;
        _phase = _Phase.idle;
      });
    }
  }

  void _showPermissionDialog(bool permanent) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Microphone needed', style: BoloText.display(22)),
        content: Text(permanent ? 'Microphone access is turned off for Bolo. A grown-up can turn it on in the phone settings.' : 'Bolo needs the microphone so your child can practise speaking. Nothing is kept unless you allow it.', style: BoloText.body(15)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Not now')),
          if (permanent) TextButton(onPressed: () { Navigator.pop(ctx); openAppSettings(); }, child: const Text('Open settings')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _phase == _Phase.learn ? _learnView() : _recordView();

  // ---------------- Figma: Audio Playback ----------------
  Widget _learnView() {
    final t = widget.target;
    final isListenFirst = widget.activity == ActivityType.listenThenSay;
    final hasAudio = t.hasReferenceAudio;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(children: [
        Text(isListenFirst ? 'LISTEN FIRST' : 'THIS WORD IS', style: BoloText.display(26, color: BoloColors.deepOrange)),
        const SizedBox(height: 12),
        Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
          Container(
            width: 230, height: 230,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFFFEFB0), border: Border.all(color: Colors.white, width: 6), boxShadow: const [BoxShadow(color: BoloColors.shadowTeal, offset: Offset(0, 6))]),
            child: ClipOval(child: Padding(padding: const EdgeInsets.all(24), child: (isListenFirst && !_revealed) ? const Center(child: Icon(Icons.help_outline_rounded, size: 90, color: BoloColors.orange)) : TargetPicture(t, size: 180))),
          ),
          Positioned(
            bottom: -34,
            child: BoloCard(
              radius: 40,
              padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 2),
              child: (isListenFirst && !_revealed) ? SizedBox(height: 70, child: Center(child: Text('?', style: BoloText.display(40, color: BoloColors.brownText)))) : UrduText(t.urduWord, size: 44),
            ),
          ),
        ]),
        const SizedBox(height: 46),
        if (!isListenFirst || _revealed) Text('${t.romanUrdu} · ${t.englishWord}', style: BoloText.body(15, color: BoloColors.mutedText)),
        const SizedBox(height: 14),
        Text(isListenFirst && !_revealed ? 'Tap to listen' : 'Listen', style: BoloText.body(15, color: BoloColors.blue, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: () async {
            if (!hasAudio) {
              // No audio asset: the word is simply revealed so the activity still works.
              setState(() => _revealed = true);
              showMessage(context, 'Reference audio has not been added yet. Read the word aloud together!');
              return;
            }
            await _playReference();
          },
          child: BoloCard(
            radius: 20,
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Container(width: 44, height: 44, decoration: BoxDecoration(shape: BoxShape.circle, color: hasAudio ? BoloColors.blue : Colors.grey), child: Icon(hasAudio ? Icons.volume_up_rounded : Icons.volume_off_rounded, color: Colors.white)),
              const SizedBox(width: 12),
              Expanded(child: Text(hasAudio ? 'Listen carefully and learn the word!' : 'Audio coming soon', style: BoloText.body(13, color: BoloColors.mutedText))),
            ]),
          ),
        ),
        const SizedBox(height: 22),
        BoloButton(label: "Let's Practise!", onPressed: () => setState(() { _revealed = true; _phase = _Phase.idle; })),
      ]),
    );
  }

  // ---------------- Figma: Recording 1 / 2 / 4 ----------------
  Widget _recordView() {
    final t = widget.target;
    final showWord = widget.activity != ActivityType.pictureNaming || ref.watch(settingsProvider).speakingHints;
    final (kicker, headline) = switch (_phase) {
      _Phase.recording => ('YOUR TURN', "I'm listening..."),
      _Phase.recorded => ('YOUR TURN', 'Your recording is ready.'),
      _Phase.checking => ('ONE MOMENT', 'Checking your answer...'),
      _ => ('READY TO SPEAK?', widget.activity == ActivityType.pictureNaming ? 'What is this?' : "Now it's your turn!"),
    };
    final recording = _phase == _Phase.recording;
    final recorded = _phase == _Phase.recorded;
    final checking = _phase == _Phase.checking;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(children: [
        Row(children: [
          Text(widget.activity.title, style: BoloText.display(22, color: BoloColors.blue)),
          const Spacer(),
          if (widget.attemptNumber > 1) Text('Attempt ${widget.attemptNumber}', style: BoloText.body(13, color: BoloColors.mutedText)),
        ]),
        const SizedBox(height: 10),
        BoloCard(
          color: BoloColors.paleMint,
          radius: 22,
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (showWord) Text('${t.romanUrdu} · ${t.englishWord}', style: BoloText.body(13, color: BoloColors.mutedText)),
                if (showWord) UrduText(t.urduWord, size: 52, align: TextAlign.start) else Text('Say what you see', style: BoloText.display(22, color: BoloColors.brownText)),
              ]),
            ),
            TargetPicture(t, size: 110, showLabel: false),
          ]),
        ),
        const SizedBox(height: 20),
        Text(kicker, style: BoloText.body(13, color: BoloColors.deepOrange, weight: FontWeight.w700)),
        Text(headline, textAlign: TextAlign.center, style: BoloText.display(30, color: BoloColors.darkBlue, weight: FontWeight.w500)),
        const SizedBox(height: 14),
        _Waveform(bars: _bars, active: recording),
        const SizedBox(height: 16),
        _bigButton(recording: recording, recorded: recorded, checking: checking),
        const SizedBox(height: 10),
        Text(
          recording ? _fmt(_elapsedMs) : recorded ? 'Recorded ${_fmt(_elapsedMs)}' : checking ? 'This takes a few seconds' : 'Tap the microphone to begin',
          style: BoloText.body(14, color: BoloColors.mutedText),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, textAlign: TextAlign.center, style: BoloText.body(13.5, color: BoloColors.coral, weight: FontWeight.w600))),
        const SizedBox(height: 14),
        if (recording)
          TextButton(onPressed: _stopRecording, child: Text('Stop Recording', style: BoloText.body(16, color: BoloColors.darkBlue, weight: FontWeight.w700)))
        else if (recorded) ...[
          TextButton.icon(onPressed: _tryAgain, icon: const CircleAvatar(backgroundColor: Colors.white, child: Icon(Icons.mic_rounded, color: BoloColors.blue)), label: Text('Try Again', style: BoloText.body(16, color: BoloColors.darkBlue, weight: FontWeight.w700))),
          const SizedBox(height: 8),
          BoloButton(label: 'Check My Answer', onPressed: _check, icon: Icons.chevron_right_rounded),
        ] else if (!checking)
          TextButton.icon(
            onPressed: _playReference,
            icon: const CircleAvatar(backgroundColor: Colors.white, child: Icon(Icons.volume_up_rounded, color: BoloColors.blue)),
            label: Text(t.hasReferenceAudio ? 'Listen Again' : 'Audio coming soon', style: BoloText.body(16, color: BoloColors.darkBlue, weight: FontWeight.w700)),
          ),
      ]),
    );
  }

  Widget _bigButton({required bool recording, required bool recorded, required bool checking}) {
    final Color face = recording ? BoloColors.coral : recorded ? const Color(0xFF63DB00) : BoloColors.orange;
    final Color lip = recording ? const Color(0xFFB5392A) : recorded ? const Color(0xFF2F8F00) : const Color(0xFFB8520A);
    final IconData icon = recording ? Icons.stop_rounded : recorded ? (_playingBack ? Icons.pause_rounded : Icons.play_arrow_rounded) : Icons.mic_rounded;
    return Semantics(
      button: true,
      label: recording ? 'Stop recording' : recorded ? (_playingBack ? 'Pause playback' : 'Play your recording') : 'Start recording',
      child: GestureDetector(
        onTap: checking ? null : (recording ? _stopRecording : recorded ? _togglePlayback : _startRecording),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 140, height: 140,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, boxShadow: [BoxShadow(color: lip, offset: const Offset(0, 8)), if (recording) BoxShadow(color: BoloColors.coral.withValues(alpha: .4), blurRadius: 24, spreadRadius: 6)]),
          child: Container(
            decoration: BoxDecoration(shape: BoxShape.circle, color: face),
            child: checking ? const Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator(color: Colors.white, strokeWidth: 5)) : Icon(icon, color: Colors.white, size: 64),
          ),
        ),
      ),
    );
  }
}

class _Waveform extends StatelessWidget {
  const _Waveform({required this.bars, required this.active});
  final List<double> bars;
  final bool active;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 50,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (final b in bars)
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 5, margin: const EdgeInsets.symmetric(horizontal: 2),
                height: active ? 8 + 40 * b : 8 + 24 * (b * .5),
                decoration: BoxDecoration(color: active ? BoloColors.coral : const Color(0xFFB4E6DE), borderRadius: BorderRadius.circular(3)),
              ),
          ],
        ),
      );
}
