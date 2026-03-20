import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'dashboard_screen.dart';
import 'history_screen.dart';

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
      DashboardScreen(state: widget.state),
      const _BrowseScreen(),
      HistoryScreen(state: widget.state),
      const _SearchScreen(),
      _ProfileScreen(state: widget.state),
    ];

    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) async {
          setState(() => index = value);
          if (value == 2) {
            await widget.state.refreshHistory();
          }
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Browse'),
          NavigationDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music), label: 'Library'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class _BrowseScreen extends StatelessWidget {
  const _BrowseScreen();

  @override
  Widget build(BuildContext context) {
    final cards = ['Morning Focus', 'Deep Work', 'Evening Stretch', 'Study Sprints'];
    return Scaffold(
      appBar: AppBar(title: const Text('Browse')),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: cards.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12),
        itemBuilder: (_, i) => Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(colors: [Colors.blueGrey.shade700, Colors.indigo.shade400]),
          ),
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Text(cards[i], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 16)),
          ),
        ),
      ),
    );
  }
}

class _SearchScreen extends StatelessWidget {
  const _SearchScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: const Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            SearchBar(hintText: 'Search activities, playlists, moods...'),
            SizedBox(height: 18),
            ListTile(leading: Icon(Icons.trending_up), title: Text('Trending: Focus Music')),
            ListTile(leading: Icon(Icons.local_fire_department_outlined), title: Text('Popular: Running Sessions')),
            ListTile(leading: Icon(Icons.auto_awesome_outlined), title: Text('Recommended: Calm coding')),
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
      appBar: AppBar(title: const Text('Profile')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('User ID', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            SelectableText(state.session?.userId ?? '-'),
            const SizedBox(height: 20),
            OutlinedButton.icon(onPressed: state.logout, icon: const Icon(Icons.logout), label: const Text('Log out')),
          ],
        ),
      ),
    );
  }
}
