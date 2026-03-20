import 'package:flutter/material.dart';

import '../state/app_state.dart';

class MusicHomeScreen extends StatelessWidget {
  final AppState state;
  const MusicHomeScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final featured = ['For You', 'Workout Hits', 'Focus Flow', 'Night Coding'];
    return Scaffold(
      backgroundColor: const Color(0xFF111017),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Browse'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            height: 170,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(colors: [Color(0xFF622774), Color(0xFF2B4DAA)]),
            ),
            child: const Padding(
              padding: EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Made for Rookie', style: TextStyle(color: Colors.white70)),
                  Spacer(),
                  Text('Today\'s Focus Mix', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          const Text('Quick Actions', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _chip(context, 'Start Running', () => state.startActivity('running')),
              _chip(context, 'Start Working', () => state.startActivity('working')),
              _chip(context, 'Stop + Summary', state.stopActivity),
              _chip(context, 'Generate Music', state.queueMusic),
            ],
          ),
          const SizedBox(height: 24),
          const Text('Featured Playlists', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: 10),
          SizedBox(
            height: 160,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: featured.length,
              separatorBuilder: (_, index) => const SizedBox(width: 12),
              itemBuilder: (_, i) => Container(
                width: 140,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: Colors.primaries[(i + 3) % Colors.primaries.length].shade400,
                ),
                padding: const EdgeInsets.all(12),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Text(featured[i], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(state.status, style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String label, Future<void> Function() onTap) {
    return ActionChip(
      backgroundColor: const Color(0xFF242433),
      side: BorderSide.none,
      label: Text(label, style: const TextStyle(color: Colors.white)),
      onPressed: () async {
        await onTap();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$label done')));
        }
      },
    );
  }
}
