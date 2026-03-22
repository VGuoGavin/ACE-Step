import 'package:flutter/material.dart';

import '../state/app_state.dart';

class HistoryScreen extends StatelessWidget {
  final AppState state;
  const HistoryScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111017),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Library'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Activities',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          ...state.activityHistory.map(
            (item) => ListTile(
              title: Text('${item.activityType} • ${item.durationSeconds}s'),
              subtitle: Text('Distance: ${item.distanceKm} km'),
            ),
          ),
          const Divider(),
          const Text(
            'Music Tasks',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          ...state.musicHistory.map(
            (item) => ListTile(
              title: Text('${item.provider} • ${item.status}'),
              subtitle: Text(item.id),
            ),
          ),
        ],
      ),
    );
  }
}
