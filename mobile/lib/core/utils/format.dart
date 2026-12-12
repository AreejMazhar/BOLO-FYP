import 'package:intl/intl.dart';

import '../../models/session_model.dart';
import '../../models/vocabulary_model.dart';

String formatDateTime(DateTime d) => DateFormat('d MMM yyyy, h:mm a').format(d.toLocal());
String formatDate(DateTime d) => DateFormat('d MMM yyyy').format(d.toLocal());

String formatMs(int? ms) {
  if (ms == null) return 'Not available';
  final s = (ms / 1000).round();
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

/// Short, honest description of a stored session's result for parents.
String describeResult(ActivitySession s) {
  if (s.activity.isExpressive) {
    final st = RecognitionStatus.fromId(s.outcomes.isEmpty ? null : s.outcomes.first.recognitionStatus);
    return st.label;
  }
  final evidence = s.evidenceCount;
  return evidence == 0 ? 'Completed' : '${s.correctCount} of $evidence correct';
}

/// Words of a session, e.g. "سیب (Apple)". Unknown ids (removed content) fall back to the id.
String targetsLabel(ActivitySession s, ContentLibrary lib, {bool urdu = true}) {
  final seen = <String>{};
  final parts = <String>[];
  for (final o in s.outcomes) {
    if (!seen.add(o.targetId)) continue;
    final t = lib.byId(o.targetId);
    parts.add(t == null ? o.targetId : (urdu ? '${t.urduWord} (${t.englishWord})' : t.englishWord));
  }
  return parts.join(', ');
}
