import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/notes/presentation/home_screen.dart';
import '../features/security/presentation/lock_gate.dart';
import '../features/settings/application/settings_controller.dart';
import '../features/splash/presentation/splash_gate.dart';
import 'theme.dart';

class LikhavatApp extends ConsumerWidget {
  const LikhavatApp({this.showSplash = true, super.key});
  final bool showSplash;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'Likhavat',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    themeMode: ref.watch(settingsProvider.select((s) => s.themeMode)),
    builder: (context, child) {
      final app = LockGate(child: child!);
      // Screens without an app bar need this for a readable clock and battery.
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: systemBarStyle(Theme.of(context).brightness),
        child: showSplash ? SplashGate(child: app) : app,
      );
    },
    home: const HomeScreen(),
  );
}
