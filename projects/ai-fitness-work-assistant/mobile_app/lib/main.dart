import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'screens/auth_screen.dart';
import 'screens/main_shell_screen.dart';
import 'screens/splash_screen.dart';
import 'state/app_state.dart';

void main() {
  runApp(const AfwaApp());
}

class AfwaApp extends StatefulWidget {
  const AfwaApp({super.key});

  @override
  State<AfwaApp> createState() => _AfwaAppState();
}

class _AfwaAppState extends State<AfwaApp> {
  final AppState state = AppState();
  bool showSplash = true;

  @override
  void initState() {
    super.initState();
    state.addListener(_onChanged);
  }

  @override
  void dispose() {
    state.removeListener(_onChanged);
    state.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    final isBuilding = phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.transientCallbacks;
    if (isBuilding) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {});
      });
      return;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AFWA',
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF6F7FB),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF7C4DFF),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF111017),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF8A6BFF),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: ThemeMode.system,
      home: showSplash
          ? SplashScreen(onDone: () => setState(() => showSplash = false))
          : (state.session == null
                ? AuthScreen(state: state)
                : MainShellScreen(state: state)),
    );
  }
}
