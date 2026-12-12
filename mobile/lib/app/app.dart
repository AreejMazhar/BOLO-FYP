import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'routes.dart';
import 'theme.dart';

class BoloApp extends ConsumerWidget {
  const BoloApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        title: 'Bolo',
        debugShowCheckedModeBanner: false,
        theme: buildBoloTheme(),
        routerConfig: ref.watch(routerProvider),
      );
}
