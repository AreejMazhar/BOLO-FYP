import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/theme.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e) {
    runApp(_SetupError(message: '$e'));
    return;
  }
  runApp(const ProviderScope(child: BoloApp()));
}

/// Shown instead of a crash when Firebase has not been configured (see docs/setup_guide.md).
class _SetupError extends StatelessWidget {
  const _SetupError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: buildBoloTheme(),
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.settings_suggest_rounded, size: 64, color: BoloColors.blue),
                const SizedBox(height: 16),
                Text('Firebase is not configured', style: BoloText.display(24)),
                const SizedBox(height: 12),
                Text('Run `flutterfire configure` in the mobile/ folder and rebuild. See docs/setup_guide.md.\n\n$message',
                    textAlign: TextAlign.center, style: BoloText.body(14)),
              ]),
            ),
          ),
        ),
      );
}
