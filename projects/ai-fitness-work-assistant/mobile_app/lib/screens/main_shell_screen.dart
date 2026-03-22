import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'history_screen.dart';
import 'music_home_screen.dart';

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
      MusicHomeScreen(state: widget.state),
      const _SearchScreen(),
      HistoryScreen(state: widget.state),
      _ProfileScreen(state: widget.state),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF111017),
      body: pages[index],
      bottomNavigationBar: NavigationBarTheme(
        data: const NavigationBarThemeData(backgroundColor: Color(0xFF191824)),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (value) async {
            setState(() => index = value);
            if (value == 2) {
              await widget.state.refreshHistory();
            }
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
            NavigationDestination(
              icon: Icon(Icons.library_music_outlined),
              selectedIcon: Icon(Icons.library_music),
              label: 'Library',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchScreen extends StatelessWidget {
  const _SearchScreen();

  @override
  Widget build(BuildContext context) {
    final terms = ['Lo-fi coding', 'Running mix', 'Deep focus', 'Calm piano'];
    return Scaffold(
      backgroundColor: const Color(0xFF111017),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Search'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const SearchBar(hintText: 'Artists, songs, moods...'),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                itemCount: terms.length,
                itemBuilder: (_, i) => ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        Colors.primaries[(i + 5) % Colors.primaries.length],
                  ),
                  title: Text(terms[i]),
                  subtitle: const Text('Suggested for you'),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileScreen extends StatelessWidget {
  final AppState state;
  const _ProfileScreen({required this.state});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111017),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Profile'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CircleAvatar(radius: 32, child: Icon(Icons.person, size: 30)),
            const SizedBox(height: 12),
            const Text(
              'Rookie',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            SelectableText(
              state.session?.userId ?? '-',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: state.logout,
              icon: const Icon(Icons.logout),
              label: const Text('Log out'),
            ),
          ],
        ),
      ),
    );
  }
}
