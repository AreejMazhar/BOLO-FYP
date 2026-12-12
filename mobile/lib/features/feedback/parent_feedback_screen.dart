import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/utils/format.dart';
import '../../models/child_model.dart';
import '../../models/progress_model.dart';
import '../../models/session_model.dart';
import '../../models/vocabulary_model.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';

/// Parent-facing summary of the latest attempt (requires the parent gate).
class ParentFeedbackScreen extends ConsumerWidget {
  const ParentFeedbackScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(lastResultProvider);
    if (result == null) return BoloScaffold(child: Center(child: BoloButton.blue('Back', () => context.pop())));
    return SessionDetailView(session: result.session, analysis: result.analysis, adaptive: result.outcome.adaptive.where((a) => result.session.outcomes.any((o) => o.targetId == a.targetId)).toList());
  }
}

/// Shared by the post-attempt parent view and the history detail screen.
class SessionDetailView extends ConsumerWidget {
  const SessionDetailView({super.key, required this.session, this.analysis, this.adaptive = const []});
  final ActivitySession session;
  final SpeechAnalysis? analysis;
  final List<AdaptiveState> adaptive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(contentProvider).valueOrNull;
    final child = ref.watch(activeChildProvider);
    if (lib == null || child == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final stored = ref.watch(adaptiveProvider).valueOrNull ?? const [];
    final states = adaptive.isNotEmpty ? adaptive : stored.where((a) => session.outcomes.any((o) => o.targetId == a.targetId)).toList();
    final o = session.outcomes.isEmpty ? null : session.outcomes.first;
    final target = o == null ? null : lib.byId(o.targetId);
    final speaking = session.activity.isExpressive;
    final status = RecognitionStatus.fromId(o?.recognitionStatus);
    final transcription = o?.transcription ?? analysis?.rawTranscription;
    final retained = session.details['audio_retained'] == true;
    final fallback = session.details['local_fallback'] == true || (analysis?.isLocalFallback ?? false);

    return BoloScaffold(
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          RoundIconButton(icon: Icons.arrow_back_ios_new_rounded, onTap: () => context.pop(), tooltip: 'Back'),
          const SizedBox(width: 12),
          Expanded(child: Text('Practice feedback', style: BoloText.display(26, color: BoloColors.brownText))),
        ]),
        const SizedBox(height: 14),
        _Section('Practice summary', [
          _Row('Child', '${child.name} (age ${child.age})'),
          _Row('Activity', session.activity.title),
          _Row('Level', session.difficulty.label),
          if (speaking && target != null) _UrduRow('Target word', target.urduWord, '${target.englishWord} (${target.romanUrdu})') else _Row('Words', targetsLabel(session, lib, urdu: false)),
          _Row('Date and time', formatDateTime(session.createdAt)),
          _Row('Attempt number', '${session.attemptNumber}'),
          _Row('Completion', session.completed ? 'Completed' : 'Not completed'),
          _Row('Stars', '${session.starsAwarded}'),
        ]),
        if (speaking) ...[
          _Section('Speech recognition', [
            _Row('Target word', target?.urduWord ?? '-'),
            _UrduRow('Recognised transcription', (transcription == null || transcription.isEmpty) ? null : transcription, (transcription == null || transcription.isEmpty) ? 'Not available' : null),
            _Row('Processing status', status.label),
            _Row('Recognition model', session.modelName ?? 'Not available'),
            if (analysis?.confidence != null) _Row('Model confidence', analysis!.confidence!.toStringAsFixed(2)),
            if (analysis?.exploratorySimilarity != null) _Row('Text similarity (exploratory)', '${analysis!.exploratorySimilarity!.toStringAsFixed(0)}%  - not a pronunciation score'),
          ], note: fallback ? 'The Bolo server could not be reached, so no recognition was done. This attempt was saved as practice only.' : (analysis?.parentSummary)),
          _Section('Recording', [
            _Row('Recording duration', formatMs(session.recordingDurationMs)),
            _Row('Original audio', retained ? 'Kept with your consent' : 'Not kept (discarded after processing)'),
            _Row('Audio quality (automatic)', analysis?.audioQuality ?? '${session.details['audio_quality'] ?? 'Not available'}'),
            if (analysis != null && analysis!.audioIssues.isNotEmpty) _Row('Notes', analysis!.audioIssues.join(' ')),
          ]),
        ] else
          _Section('Result', [
            _Row('Outcome', describeResult(session)),
            if (session.details['rounds'] is List)
              for (final r in (session.details['rounds'] as List).whereType<Map>().where((r) => r.containsKey('selectionAccuracy')))
                _Row('Basket accuracy', 'Selection ${(100 * (r['selectionAccuracy'] as num)).round()}%, recall ${(100 * (r['recallAccuracy'] as num)).round()}%'),
          ]),
        _Section('Recommendation', [
          Text(analysis?.recommendation ?? (states.isNotEmpty ? states.first.message : 'Keep practising a little each day.'), style: BoloText.body(14)),
          for (final a in states)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '${lib.byId(a.targetId)?.englishWord ?? a.targetId}: ${a.message}  (${a.correctObservations} of ${a.observations} clear results · ${a.isFallback ? 'fallback rule, not BKT' : 'Bayesian Knowledge Tracing'})',
                style: BoloText.body(12.5, color: BoloColors.mutedText),
              ),
            ),
        ]),
        const LabelledDisclaimer('Speech-recognition output is not proof of clinically correct pronunciation. Bolo does not diagnose speech disorders.'),
        const SizedBox(height: 14),
        BoloButton.blue('Download Session Report', () => _download(context, ref, child, lib, states), icon: Icons.picture_as_pdf_rounded),
      ]),
    );
  }

  Future<void> _download(BuildContext context, WidgetRef ref, ChildProfile child, ContentLibrary lib, List<AdaptiveState> states) async {
    try {
      final svc = ref.read(reportServiceProvider);
      final bytes = await svc.sessionReport(child: child, session: session, lib: lib, analysis: analysis, adaptive: states.isEmpty ? null : states.first);
      await svc.share(bytes, 'bolo_session_${child.name}_${session.createdAt.millisecondsSinceEpoch}.pdf');
    } catch (_) {
      if (context.mounted) showMessage(context, 'The report could not be created. Check your connection (fonts download once) and try again.');
    }
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children, {this.note});
  final String title;
  final List<Widget> children;
  final String? note;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: BoloCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: BoloText.display(18, color: BoloColors.darkTurquoise)),
            const SizedBox(height: 8),
            ...children,
            if (note != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(note!, style: BoloText.body(12.5, color: BoloColors.mutedText))),
          ]),
        ),
      );
}

class _Row extends StatelessWidget {
  const _Row(this.k, this.v);
  final String k, v;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text(k, style: BoloText.body(12.5, color: BoloColors.mutedText))),
          Expanded(child: Text(v, style: BoloText.body(14, weight: FontWeight.w600))),
        ]),
      );
}

class _UrduRow extends StatelessWidget {
  const _UrduRow(this.k, this.urdu, this.note);
  final String k;
  final String? urdu, note;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(width: 130, child: Text(k, style: BoloText.body(12.5, color: BoloColors.mutedText))),
          if (urdu != null) UrduText(urdu!, size: 24, align: TextAlign.start),
          if (urdu != null && note != null) const SizedBox(width: 8),
          if (note != null) Expanded(child: Text(note!, style: BoloText.body(14, weight: FontWeight.w600))),
        ]),
      );
}
