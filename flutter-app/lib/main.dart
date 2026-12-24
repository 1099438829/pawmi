import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: PawmiApp()));
}

class PawmiApp extends StatelessWidget {
  const PawmiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Pawmi 帕米',
      debugShowCheckedModeBanner: false,
      theme: pawmiTheme(),
      routerConfig: appRouter,
    );
  }
}
