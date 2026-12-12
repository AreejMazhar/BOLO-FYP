import '../core/errors/app_exception.dart';
import '../core/utils/adaptive_fallback.dart';
import '../models/progress_model.dart';
import '../models/session_model.dart';
import 'api_service.dart';
import 'firebase_service.dart';

class SubmitOutcome {
  SubmitOutcome({required this.starsAwarded, required this.totalStars, required this.adaptive, required this.newBadges, required this.viaBackend, required this.duplicate});
  final int starsAwarded;
  final int totalStars;
  final List<AdaptiveState> adaptive;
  final List<String> newBadges;
  final bool viaBackend;
  final bool duplicate;
}

/// Saves activity results. Primary path: FastAPI (stores the session, runs pyBKT, awards stars).
/// If the server is unreachable, the session is written straight to Firestore with the same id
/// (so a later retry cannot double-award) and a clearly labelled rule-based fallback is stored.
class ProgressService {
  ProgressService({required this.api, required this.firebase});
  final ApiService api;
  final FirebaseService firebase;

  Future<SubmitOutcome> submit({required String parentUid, required ActivitySession session, required List<ActivitySession> history}) async {
    try {
      final r = await api.submitAttempt(session);
      return SubmitOutcome(
        starsAwarded: r.starsAwarded,
        totalStars: r.totalStars,
        adaptive: r.adaptive,
        newBadges: r.newBadges,
        viaBackend: true,
        duplicate: r.duplicate,
      );
    } on BackendUnavailable {
      return _offline(parentUid, session, history);
    }
  }

  Future<SubmitOutcome> _offline(String uid, ActivitySession s, List<ActivitySession> history) async {
    final w = await firebase.writeSessionOnce(uid, s);
    final all = [...history.where((h) => h.sessionId != s.sessionId), s];
    final states = <AdaptiveState>[];
    for (final id in s.outcomes.map((o) => o.targetId).toSet()) {
      final st = AdaptiveFallback.state(id, all);
      await firebase.saveAdaptive(uid, s.childId, st);
      states.add(st);
    }
    var badges = <String>[];
    if (w.created) {
      badges = BadgeRules.earned(all, w.totalStars).toList();
      await firebase.addBadges(uid, s.childId, badges);
    }
    return SubmitOutcome(
      starsAwarded: w.created ? s.starsAwarded : 0,
      totalStars: w.totalStars,
      adaptive: states,
      newBadges: badges,
      viaBackend: false,
      duplicate: !w.created,
    );
  }
}
