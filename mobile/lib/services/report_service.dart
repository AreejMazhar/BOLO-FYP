import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/constants/app_strings.dart';
import '../core/utils/adaptive_fallback.dart';
import '../core/utils/format.dart';
import '../models/child_model.dart';
import '../models/progress_model.dart';
import '../models/session_model.dart';
import '../models/vocabulary_model.dart';

/// Builds PDF reports from stored records only. Parents save or share the file themselves
/// (Bolo has no therapist account or dashboard).
class ReportService {
  pw.Font? _urdu;
  pw.Font? _base;
  pw.Font? _bold;
  bool urduAvailable = false;

  Future<void> _loadFonts() async {
    if (_base != null) return;
    _base = await PdfGoogleFonts.notoSansRegular();
    _bold = await PdfGoogleFonts.notoSansBold();
    try {
      _urdu = await PdfGoogleFonts.notoNaskhArabicRegular();
      urduAvailable = true;
    } catch (_) {
      urduAvailable = false; // offline: Urdu text is replaced by its romanisation
    }
  }

  pw.ThemeData get _theme => pw.ThemeData.withFont(base: _base!, bold: _bold!, fontFallback: [if (_urdu != null) _urdu!]);

  pw.Widget _urduText(String urdu, String roman, {double size = 18}) {
    if (urduAvailable && _urdu != null) {
      return pw.Text(urdu, textDirection: pw.TextDirection.rtl, style: pw.TextStyle(font: _urdu, fontSize: size));
    }
    return pw.Text(roman, style: pw.TextStyle(fontSize: size * .7));
  }

  static const _teal = PdfColor.fromInt(0xFF159BAE);
  static const _muted = PdfColor.fromInt(0xFF5E8A90);

  pw.Widget _header(String title, ChildProfile child) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text('BOLO', style: pw.TextStyle(fontSize: 26, fontWeight: pw.FontWeight.bold, color: const PdfColor.fromInt(0xFFF47B16))),
          pw.Text(formatDateTime(DateTime.now()), style: const pw.TextStyle(fontSize: 9, color: _muted)),
        ]),
        pw.SizedBox(height: 4),
        pw.Text(title, style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold, color: _teal)),
        pw.Text('${child.name} · Age ${child.age}', style: const pw.TextStyle(fontSize: 11)),
        pw.Divider(color: _teal),
      ]);

  pw.Widget _footer() => pw.Container(
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Text('${AppStrings.disclaimer} Speech-recognition output is not proof of clinically correct pronunciation.', style: const pw.TextStyle(fontSize: 8, color: _muted)),
      );

  pw.Widget _section(String t) => pw.Padding(padding: const pw.EdgeInsets.only(top: 12, bottom: 4), child: pw.Text(t, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _teal)));

  pw.Widget _kv(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.SizedBox(width: 150, child: pw.Text(k, style: const pw.TextStyle(fontSize: 10, color: _muted))),
          pw.Expanded(child: pw.Text(v, style: const pw.TextStyle(fontSize: 10))),
        ]),
      );

  // ---------------- individual session report ----------------
  Future<Uint8List> sessionReport({
    required ChildProfile child,
    required ActivitySession session,
    required ContentLibrary lib,
    SpeechAnalysis? analysis,
    AdaptiveState? adaptive,
  }) async {
    await _loadFonts();
    final doc = pw.Document(theme: _theme, title: 'Bolo session report');
    final o = session.outcomes.isEmpty ? null : session.outcomes.first;
    final target = o == null ? null : lib.byId(o.targetId);
    final status = RecognitionStatus.fromId(o?.recognitionStatus);
    final transcription = o?.transcription ?? analysis?.rawTranscription;
    final retained = session.details['audio_retained'] == true;

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      header: (_) => _header('Individual Session Report', child),
      footer: (_) => _footer(),
      build: (_) => [
        _section('Practice summary'),
        _kv('Child', '${child.name} (age ${child.age})'),
        _kv('Activity', session.activity.title),
        _kv('Difficulty', session.difficulty.label),
        if (session.activity.isExpressive && target != null) ...[
          pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 2), child: pw.Row(children: [pw.SizedBox(width: 150, child: pw.Text('Target word', style: const pw.TextStyle(fontSize: 10, color: _muted))), _urduText(target.urduWord, target.romanUrdu, size: 20), pw.SizedBox(width: 8), pw.Text('${target.englishWord} (${target.romanUrdu})', style: const pw.TextStyle(fontSize: 10))])),
        ] else
          _kv('Words', session.outcomes.isEmpty ? 'None' : session.outcomes.map((x) => lib.byId(x.targetId)?.englishWord ?? x.targetId).toSet().join(', ')),
        _kv('Date and time', formatDateTime(session.createdAt)),
        _kv('Attempt number', '${session.attemptNumber}'),
        _kv('Completion', session.completed ? 'Completed' : 'Not completed'),
        _kv('Stars awarded', '${session.starsAwarded}'),
        if (session.activity.isExpressive) ...[
          _section('Speech recognition'),
          _kv('Recognition status', status.label),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 2),
            child: pw.Row(children: [
              pw.SizedBox(width: 150, child: pw.Text('Recognised transcription', style: const pw.TextStyle(fontSize: 10, color: _muted))),
              if (transcription == null || transcription.isEmpty) pw.Text('Not available', style: const pw.TextStyle(fontSize: 10)) else _urduText(transcription, transcription, size: 15),
            ]),
          ),
          _kv('Recognition model', session.modelName ?? 'Not available'),
          if (analysis?.confidence != null) _kv('Model confidence', analysis!.confidence!.toStringAsFixed(2)),
          _section('Recording and audio information'),
          _kv('Recording duration', formatMs(session.recordingDurationMs)),
          _kv('Audio retained', retained ? 'Yes (with guardian consent)' : 'No. The recording was discarded after processing.'),
          if ((analysis?.audioQuality ?? session.details['audio_quality']) != null) _kv('Audio quality (automatic check)', '${analysis?.audioQuality ?? session.details['audio_quality']}'),
          if (analysis != null && analysis.audioIssues.isNotEmpty) _kv('Audio notes', analysis.audioIssues.join(' ')),
          _section('Recommendation'),
          pw.Text(analysis?.recommendation ?? (adaptive?.message ?? 'Practise this word again when your child is ready.'), style: const pw.TextStyle(fontSize: 10)),
        ] else ...[
          _section('Result'),
          _kv('Outcome', describeResult(session)),
        ],
        if (adaptive != null) ...[
          _section('Adaptive practice suggestion'),
          _kv('Suggestion', adaptive.message),
          _kv('Evidence', '${adaptive.correctObservations} of ${adaptive.observations} usable observations'),
          _kv('Method', adaptive.isFallback ? 'Rule-based fallback (not Bayesian Knowledge Tracing)' : 'Bayesian Knowledge Tracing (pyBKT)'),
        ],
      ],
    ));
    return doc.save();
  }

  // ---------------- overall progress report ----------------
  Future<Uint8List> progressReport({
    required ChildProfile child,
    required List<ActivitySession> sessions,
    required ProgressStats stats,
    required ContentLibrary lib,
    required List<AdaptiveState> adaptive,
    required Set<String> badges,
  }) async {
    await _loadFonts();
    final doc = pw.Document(theme: _theme, title: 'Bolo progress report');
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final recent = sessions.reversed.take(30).toList();

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      header: (_) => _header('Overall Progress Report', child),
      footer: (_) => _footer(),
      build: (_) => [
        _section('Child profile'),
        _kv('Name', child.name),
        _kv('Age', '${child.age}'),
        _kv('Practice level', '${child.level}'),
        _section('Practice statistics'),
        _kv('Total practice sessions', '${stats.totalSessions}'),
        _kv('Completed activities', '${stats.completedSessions}'),
        _kv('Total practice time', ProgressStats.formatDuration(stats.totalPracticeMs)),
        _kv('Practice time this week', ProgressStats.formatDuration(stats.weeklyPracticeMs)),
        _kv('Speaking attempts', '${stats.speakingAttempts}'),
        _kv('Receptive activities (sessions)', '${stats.receptiveSessions}; ${stats.receptiveCorrect} of ${stats.receptiveEvidence} answers correct'),
        _kv('Expressive activities (sessions)', '${stats.expressiveSessions}; target recognised in ${stats.expressiveCorrect} of ${stats.expressiveEvidence} clear recognition results'),
        _kv('Current day streak', '${stats.streakDays}'),
        _section('Weekly activity summary (this week)'),
        pw.TableHelper.fromTextArray(
          headers: days,
          data: [for (var r = 0; r < 1; r++) [for (var i = 0; i < 7; i++) '${stats.weeklySessionsByDay[i]}']],
          cellStyle: const pw.TextStyle(fontSize: 10),
          headerStyle: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
        _section('Category progress'),
        pw.TableHelper.fromTextArray(
          headers: ['Category', 'Words practised'],
          data: [
            for (final c in stats.categories) [c.category.englishName, c.hasContent ? '${c.practised} of ${c.total}' : 'No content yet'],
          ],
          cellStyle: const pw.TextStyle(fontSize: 10),
          headerStyle: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
        ),
        _section('Rewards and achievements'),
        _kv('Total stars', '${child.totalStars}'),
        _kv('Badges earned', badges.isEmpty ? 'None yet' : badges.map((b) => BadgeRules.names[b] ?? b).join(', ')),
        _section('Adaptive practice recommendations'),
        if (adaptive.isEmpty)
          pw.Text('Bolo needs more practice data before it can suggest words.', style: const pw.TextStyle(fontSize: 10))
        else ...[
          pw.TableHelper.fromTextArray(
            headers: ['Word', 'Evidence', 'Suggestion'],
            data: [
              for (final a in adaptive) [lib.byId(a.targetId)?.englishWord ?? a.targetId, '${a.correctObservations}/${a.observations}', a.message],
            ],
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text('Method: ${adaptive.any((a) => a.isFallback) ? 'includes rule-based fallback estimates (not BKT)' : 'Bayesian Knowledge Tracing (pyBKT)'}. Suggestions are for practice planning only and do not predict clinical speech ability.', style: const pw.TextStyle(fontSize: 8, color: _muted)),
        ],
        _section('Recent activity history (latest ${recent.length})'),
        if (recent.isEmpty)
          pw.Text('No activities recorded yet.', style: const pw.TextStyle(fontSize: 10))
        else
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Activity', 'Word(s)', 'Heard as', 'Result'],
            data: [
              for (final s in recent)
                [
                  formatDate(s.createdAt),
                  s.activity.title,
                  targetsLabel(s, lib, urdu: false),
                  s.activity.isExpressive ? ((s.outcomes.first.transcription ?? '').isEmpty ? 'n/a' : s.outcomes.first.transcription!) : '-',
                  describeResult(s),
                ],
            ],
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
            columnWidths: {0: const pw.FlexColumnWidth(1.3), 1: const pw.FlexColumnWidth(1.6), 2: const pw.FlexColumnWidth(1.6), 3: const pw.FlexColumnWidth(1.2), 4: const pw.FlexColumnWidth(1.8)},
          ),
      ],
    ));
    return doc.save();
  }

  Future<void> share(Uint8List bytes, String filename) => Printing.sharePdf(bytes: bytes, filename: filename);
}
