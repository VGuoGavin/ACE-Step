import 'package:flutter/material.dart';

import '../state/app_state.dart';
import 'history_screen.dart';

class DashboardScreen extends StatelessWidget {
  final AppState state;
  const DashboardScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Home')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                ElevatedButton(
                  onPressed: () => state.startActivity('running'),
                  child: const Text('Start Running'),
                ),
                ElevatedButton(
                  onPressed: () => state.startActivity('reading'),
                  child: const Text('Start Reading'),
                ),
                ElevatedButton(
                  onPressed: () => state.startActivity('working'),
                  child: const Text('Start Working'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: state.stopActivity,
              child: const Text('Stop + Summary'),
            ),
            ElevatedButton(
              onPressed: state.queueMusic,
              child: const Text('Generate Focus Music'),
            ),
            ElevatedButton(
              onPressed: () async {
                await state.refreshHistory();
                if (context.mounted) {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => HistoryScreen(state: state),
                    ),
                  );
                }
              },
              child: const Text('View History'),
            ),
            const SizedBox(height: 16),
            Text(state.status),
          ],
        ),
      ),
    );
  }
}
