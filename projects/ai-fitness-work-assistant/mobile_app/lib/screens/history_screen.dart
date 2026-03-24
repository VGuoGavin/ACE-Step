import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../widgets/ui_states.dart';

class HistoryScreen extends StatelessWidget {
  final AppState state;
  const HistoryScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(title: const Text('History Center')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (state.activityHistory.isEmpty && state.musicHistory.isEmpty)
            const EmptyStateView(
              title: 'No history yet',
              subtitle: 'Start a session to generate your first records.',
            ),
          const Text('Activities', style: TextStyle(fontWeight: FontWeight.bold)),
          ...state.activityHistory.map(
            (item) => Card(
              child: ListTile(
                leading: const Icon(Icons.directions_run),
                title: Text('${item.activityType} • ${item.durationSeconds ~/ 60} min'),
                subtitle: Text('Distance: ${item.distanceKm.toStringAsFixed(1)} km'),
              ),
            ),
          ),
          const Divider(),
          const Text('Music Tasks', style: TextStyle(fontWeight: FontWeight.bold)),
          ...state.musicHistory.map(
            (item) => Card(
              child: ListTile(
                leading: Icon(
                  item.status == 'completed' ? Icons.check_circle : Icons.graphic_eq,
                ),
                title: Text('${item.provider} • ${item.status}'),
                subtitle: Text(item.prompt.isNotEmpty ? item.prompt : item.id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
