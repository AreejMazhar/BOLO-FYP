import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/activities/activity_runner.dart';
import '../features/activities/activities_screen.dart';
import '../features/authentication/auth_screens.dart';
import '../features/authentication/splash_welcome.dart';
import '../features/child_dashboard/child_home_shell.dart';
import '../features/feedback/child_feedback_screen.dart';
import '../features/feedback/parent_feedback_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/parent_dashboard/parent_dashboard_screen.dart';
import '../features/parent_dashboard/parent_gate.dart';
import '../features/parent_dashboard/history_screens.dart';
import '../features/settings/settings_screen.dart';
import '../models/activity_model.dart';
import '../providers/providers.dart';

class R {
  R._();
  static const splash = '/';
  static const welcome = '/welcome';
  static const login = '/login';
  static const register = '/register';
  static const onboarding = '/onboarding';
  static const mode = '/mode';
  static const home = '/home';
  static const activity = '/activity';
  static const feedback = '/feedback';
  static const parentFeedback = '/parent-feedback';
  static const parentGate = '/parent-gate';
  static const parent = '/parent';
  static const history = '/parent/history';
  static const settings = '/settings';
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, __) => refresh.value++);
  ref.listen(parentProfileProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: R.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final auth = ref.read(authStateProvider);
      if (auth.isLoading) return null;
      final signedIn = auth.valueOrNull != null;
      const publicRoutes = {R.splash, R.welcome, R.login, R.register};
      if (!signedIn) return publicRoutes.contains(loc) ? null : R.welcome;
      if (loc == R.login || loc == R.register || loc == R.welcome) return R.mode;
      final profile = ref.read(parentProfileProvider);
      if (profile.isLoading) return null;
      final done = profile.valueOrNull?.onboardingComplete ?? false;
      if (!done && loc != R.onboarding && loc != R.splash) return R.onboarding;
      return null;
    },
    routes: [
      GoRoute(path: R.splash, builder: (_, __) => const SplashScreen()),
      GoRoute(path: R.welcome, builder: (_, __) => const WelcomeScreen()),
      GoRoute(path: R.login, builder: (_, __) => const LoginScreen()),
      GoRoute(path: R.register, builder: (_, __) => const RegisterScreen()),
      GoRoute(path: R.onboarding, builder: (_, __) => const OnboardingScreen()),
      GoRoute(path: R.mode, builder: (_, __) => const ModeSelectScreen()),
      GoRoute(
        path: R.home,
        builder: (_, state) => ChildHomeShell(initialTab: int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0),
      ),
      GoRoute(path: R.activity, builder: (_, state) => ActivityRunner(launch: state.extra as ActivityLaunch)),
      GoRoute(path: R.feedback, builder: (_, __) => const ChildFeedbackScreen()),
      GoRoute(path: R.parentFeedback, builder: (_, __) => const ParentFeedbackScreen()),
      GoRoute(path: R.parentGate, builder: (_, state) => ParentGateScreen(next: state.extra as String?)),
      GoRoute(path: R.parent, builder: (_, __) => const ParentDashboardScreen()),
      GoRoute(path: R.history, builder: (_, __) => const HistoryScreen()),
      GoRoute(path: '/parent/session/:id', builder: (_, state) => SessionDetailScreen(sessionId: state.pathParameters['id']!)),
      GoRoute(path: R.settings, builder: (_, __) => const SettingsScreen()),
    ],
  );
});
