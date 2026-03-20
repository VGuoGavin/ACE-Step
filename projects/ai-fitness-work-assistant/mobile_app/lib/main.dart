import 'package:flutter/material.dart';

import 'screens/auth_screen.dart';
import 'screens/main_shell_screen.dart';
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

  void _onChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AFWA',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.pinkAccent),
        useMaterial3: true,
      ),
      home: state.session == null ? AuthScreen(state: state) : MainShellScreen(state: state),
    );
  }
}
