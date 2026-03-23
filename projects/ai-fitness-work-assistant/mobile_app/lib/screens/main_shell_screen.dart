import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'chat_screen.dart';
import 'game_screen.dart';
import 'home_screen.dart';
import 'me_screen.dart';

class MainShellScreen extends StatefulWidget {
  final AppState state;
  const MainShellScreen({super.key, required this.state});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(state: widget.state),
      GameScreen(onJoin: () => widget.state.queueMusic()),
      ChatScreen(),
      MeScreen(state: widget.state),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF0C0C14),
      body: pages[index],
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: const Color(0xFF151523),
          indicatorColor: Colors.white12,
          labelTextStyle: MaterialStateProperty.resolveWith(
            (states) => const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (value) async {
            setState(() => index = value);
            if (value == 3) {
              await widget.state.refreshHistory();
            }
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined),
              selectedIcon: Icon(Icons.emoji_events),
              label: 'Game',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: 'Chat',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Me',
            ),
          ],
        ),
      ),
    );
  }
}
