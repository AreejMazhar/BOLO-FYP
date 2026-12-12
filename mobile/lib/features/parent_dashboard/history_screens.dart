import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/utils/format.dart';
import '../../providers/providers.dart';
import '../../shared/widgets/bolo_widgets.dart';
import '../feedback/parent_feedback_screen.dart';

/// Full activity history from stored sessions, newest first.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});
  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  bool _speakingOnly = false;

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(contentProvider).valueOrNull;
    final sessions = (ref.watch(sessionsProvider).valueOrNull ?? const []).reversed.where((s) => !_speakingOnly || s.activity.isExpressive).toList();
    return BoloScaffold(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            RoundIconButton(icon: Icons.arrow_back_ios_new_rounded, onTap: () => context.pop(), tooltip: 'Back'),
            const SizedBox(width: 12),
            Expanded(child: Text('Activity history', style: BoloText.display(26, color: BoloColors.brownText))),
            FilterChip(label: const Text('Speaking'), selected: _speakingOnly, onSelected: (v) => setState(() => _speakingOnly = v)),
          ]),
        ),
        Expanded(
          child: lib == null
              ? const Center(child: CircularProgressIndicator())
              : sessions.isEmpty
                  ? Center(child: Text('No activities yet.', style: BoloText.body(16, color: BoloColors.mutedText)))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                      itemCount: sessions.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final s = sessions[i];
                        final o = s.outcomes.isEmpty ? null : s.outcomes.first;
                        final tr = o?.transcription;
                        return BoloCard(
                          onTap: () => context.push('/parent/session/${s.sessionId}'),
                          padding: const EdgeInsets.all(14),
                          child: Row(children: [
                            Container(width: 44, height: 44, decoration: BoxDecoration(color: s.activity.color, borderRadius: BorderRadius.circular(12)), child: Icon(s.activity.icon, color: Colors.white)),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(s.activity.title, style: BoloText.display(16)),
                                Text('${formatDateTime(s.createdAt)} · Attempt ${s.attemptNumber}', style: BoloText.body(12, color: BoloColors.mutedText)),
                                Text(targetsLabel(s, lib), style: BoloText.body(13)),
                                if (s.activity.isExpressive) Text('Heard: ${(tr == null || tr.isEmpty) ? 'not available' : tr}', style: BoloText.body(12.5, color: BoloColors.mutedText)),
                                Text(describeResult(s), style: BoloText.body(12.5, color: BoloColors.darkTurquoise, weight: FontWeight.w700)),
                              ]),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: BoloColors.mutedText),
                          ]),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}

class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({super.key, required this.sessionId});
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(sessionsProvider).valueOrNull;
    if (sessions == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final match = sessions.where((s) => s.sessionId == sessionId);
    if (match.isEmpty) return BoloScaffold(child: Center(child: BoloButton.blue('Session not found. Go back', () => context.pop())));
    return SessionDetailView(session: match.first);
  }
}
