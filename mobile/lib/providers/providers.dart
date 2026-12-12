import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/activity_engine.dart';
import '../core/utils/adaptive_fallback.dart';
import '../models/child_model.dart';
import '../models/parent_model.dart';
import '../models/progress_model.dart';
import '../models/session_model.dart';
import '../models/vocabulary_model.dart';
import '../services/api_service.dart';
import '../services/audio_service.dart';
import '../services/auth_service.dart';
import '../services/firebase_service.dart';
import '../services/progress_service.dart';
import '../services/report_service.dart';
import '../services/recording_service.dart';

// ---------------- services ----------------
final authServiceProvider = Provider<AuthService>((ref) => AuthService(FirebaseAuth.instance));
final firebaseServiceProvider = Provider<FirebaseService>((ref) => FirebaseService(FirebaseFirestore.instance));
final apiServiceProvider = Provider<ApiService>((ref) => ApiService(tokenProvider: ref.read(authServiceProvider).idToken));
final progressServiceProvider = Provider<ProgressService>(
    (ref) => ProgressService(api: ref.read(apiServiceProvider), firebase: ref.read(firebaseServiceProvider)));
final reportServiceProvider = Provider<ReportService>((ref) => ReportService());
final audioServiceProvider = Provider<AudioService>((ref) {
  final s = AudioService();
  ref.onDispose(s.dispose);
  return s;
});
final recordingServiceProvider = Provider<RecordingService>((ref) {
  final s = RecordingService();
  ref.onDispose(s.dispose);
  return s;
});

// ---------------- local settings ----------------
class SettingsState {
  const SettingsState({this.sound = true, this.music = true, this.vibrate = false, this.speakingHints = true, this.notifications = true});
  final bool sound, music, vibrate, speakingHints, notifications;
  SettingsState copyWith({bool? sound, bool? music, bool? vibrate, bool? speakingHints, bool? notifications}) => SettingsState(
        sound: sound ?? this.sound,
        music: music ?? this.music,
        vibrate: vibrate ?? this.vibrate,
        speakingHints: speakingHints ?? this.speakingHints,
        notifications: notifications ?? this.notifications,
      );
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier() : super(const SettingsState()) {
    _load();
  }
  SharedPreferences? _p;

  Future<void> _load() async {
    _p = await SharedPreferences.getInstance();
    state = SettingsState(
      sound: _p!.getBool('sound') ?? true,
      music: _p!.getBool('music') ?? true,
      vibrate: _p!.getBool('vibrate') ?? false,
      speakingHints: _p!.getBool('hints') ?? true,
      notifications: _p!.getBool('notifications') ?? true,
    );
  }

  void set({bool? sound, bool? music, bool? vibrate, bool? speakingHints, bool? notifications}) {
    state = state.copyWith(sound: sound, music: music, vibrate: vibrate, speakingHints: speakingHints, notifications: notifications);
    _p?.setBool('sound', state.sound);
    _p?.setBool('music', state.music);
    _p?.setBool('vibrate', state.vibrate);
    _p?.setBool('hints', state.speakingHints);
    _p?.setBool('notifications', state.notifications);
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>((ref) => SettingsNotifier());

// ---------------- auth + profiles ----------------
final authStateProvider = StreamProvider<User?>((ref) => ref.watch(authServiceProvider).authStateChanges());

final parentProfileProvider = StreamProvider<ParentProfile?>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(null);
  return ref.watch(firebaseServiceProvider).watchParent(user.uid);
});

final childrenProvider = StreamProvider<List<ChildProfile>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) return Stream.value(const []);
  return ref.watch(firebaseServiceProvider).watchChildren(user.uid);
});

/// The child currently practising (parent's activeChildId, else the first child).
final activeChildProvider = Provider<ChildProfile?>((ref) {
  final kids = ref.watch(childrenProvider).valueOrNull ?? const [];
  if (kids.isEmpty) return null;
  final id = ref.watch(parentProfileProvider).valueOrNull?.activeChildId;
  return kids.firstWhere((k) => k.childId == id, orElse: () => kids.first);
});

final sessionsProvider = StreamProvider<List<ActivitySession>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  final child = ref.watch(activeChildProvider);
  if (user == null || child == null) return Stream.value(const []);
  return ref.watch(firebaseServiceProvider).watchSessions(user.uid, child.childId);
});

final adaptiveProvider = StreamProvider<List<AdaptiveState>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  final child = ref.watch(activeChildProvider);
  if (user == null || child == null) return Stream.value(const []);
  return ref.watch(firebaseServiceProvider).watchAdaptive(user.uid, child.childId);
});

// ---------------- content ----------------
final contentProvider = FutureProvider<ContentLibrary>((ref) async {
  final raw = await rootBundle.loadString('assets/content/content_library.json');
  var lib = ContentLibrary.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  if (ref.watch(authStateProvider).valueOrNull != null) {
    try {
      final remote = await ref.read(firebaseServiceProvider).fetchRemoteContent().timeout(const Duration(seconds: 6));
      lib = lib.mergedWith(categories: remote.categories, targets: remote.targets);
    } catch (_) {
      // Bundled library is always sufficient offline.
    }
  }
  return lib;
});

final activityEngineProvider = Provider<ActivityEngine?>((ref) {
  final lib = ref.watch(contentProvider).valueOrNull;
  return lib == null ? null : ActivityEngine(lib);
});

// ---------------- derived ----------------
final statsProvider = Provider<ProgressStats?>((ref) {
  final lib = ref.watch(contentProvider).valueOrNull;
  final sessions = ref.watch(sessionsProvider).valueOrNull;
  if (lib == null || sessions == null) return null;
  return ProgressStats.compute(sessions, lib);
});

final pathStateProvider = Provider<PathState>((ref) {
  final child = ref.watch(activeChildProvider);
  return PathState((child?.completedStages ?? const []).toSet());
});

final earnedBadgesProvider = Provider<Set<String>>((ref) {
  final child = ref.watch(activeChildProvider);
  final sessions = ref.watch(sessionsProvider).valueOrNull ?? const [];
  return {...(child?.badges ?? const []), ...BadgeRules.earned(sessions, child?.totalStars ?? 0)};
});

/// Parent gate: Parent Mode screens require passing the gate; leaving it re-arms it.
final parentUnlockedProvider = StateProvider<bool>((ref) => false);

/// Latest activity result shown on the feedback screens.
final lastResultProvider = StateProvider<ActivityResult?>((ref) => null);

class ActivityResult {
  ActivityResult({required this.session, required this.outcome, this.analysis, this.target, this.launchTitle});
  final ActivitySession session;
  final SubmitOutcome outcome;
  final SpeechAnalysis? analysis;
  final VocabularyTarget? target;
  final String? launchTitle;
}
