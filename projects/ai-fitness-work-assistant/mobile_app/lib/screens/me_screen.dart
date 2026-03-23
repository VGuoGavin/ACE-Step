import 'package:flutter/material.dart';

import '../state/app_state.dart';

class MeScreen extends StatelessWidget {
  final AppState state;
  const MeScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final session = state.session;
    return Scaffold(
      backgroundColor: const Color(0xFF0C0C14),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Me'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.white12,
                  child: const Icon(Icons.person, size: 32),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(session?.userId ?? 'Rookie',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('AI Sports & Productivity', style: TextStyle(color: Colors.white54)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),
            _buildMetric('Mindset streak', '8 days'),
            _buildMetric('Focus balance', '72% composed'),
            const SizedBox(height: 16),
            const Text('History', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: state.activityHistory.length,
                itemBuilder: (_, index) {
                  final activity = state.activityHistory[index];
                  return ListTile(
                    leading: const Icon(Icons.history, color: Colors.cyanAccent),
                    title: Text('${activity.activityType} • ${activity.durationSeconds ~/ 60} min'),
                    subtitle: Text('${activity.distanceKm.toStringAsFixed(1)} km'),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: state.logout,
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetric(String label, String value) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF14152A),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: Colors.white54)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );
}
