import 'package:flutter/material.dart';

import '../models/music_ui_models.dart';
import '../state/app_state.dart';
import 'music_test_screen.dart';
import 'player_screen.dart';

class MusicHomeScreen extends StatelessWidget {
  final AppState state;
  const MusicHomeScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111017),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Browse'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _heroCarousel(context),
          const SizedBox(height: 22),
          const Text(
            'Quick Actions',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _chip(
                context,
                'Start Running',
                () => state.startActivity('running'),
              ),
              _chip(
                context,
                'Start Working',
                () => state.startActivity('working'),
              ),
              _chip(context, 'Stop + Summary', state.stopActivity),
              _chip(context, 'Generate Music', state.queueMusic),
              _chip(
                context,
                'Music Lab',
                () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MusicTestScreen(state: state),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Featured Playlists',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 10),
          _playlistCarousel(context),
          const SizedBox(height: 16),
          Text(state.status, style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _heroCarousel(BuildContext context) {
    return SizedBox(
      height: 190,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: 3,
        separatorBuilder: (_, index) => const SizedBox(width: 12),
        itemBuilder: (_, i) => Container(
          width: MediaQuery.of(context).size.width * 0.8,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              colors: i.isEven
                  ? const [Color(0xFF622774), Color(0xFF2B4DAA)]
                  : const [Color(0xFF2A3A50), Color(0xFF58406E)],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  i == 0 ? 'Made for Rookie' : 'Fresh picks',
                  style: const TextStyle(color: Colors.white70),
                ),
                const Spacer(),
                Text(
                  i == 0
                      ? 'Today\'s Focus Mix'
                      : i == 1
                      ? 'Energy Booster'
                      : 'Calm Coding',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _playlistCarousel(BuildContext context) {
    return SizedBox(
      height: 180,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: demoPlaylists.length,
        separatorBuilder: (_, index) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final item = demoPlaylists[i];
          return GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PlayerScreen(item: item, state: state),
              ),
            ),
            child: Container(
              width: 150,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: const Color(0xFF222130),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Image.network(
                      item.coverUrl,
                      fit: BoxFit.cover,
                      width: double.infinity,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    String label,
    Future<void> Function() onTap,
  ) {
    return ActionChip(
      backgroundColor: const Color(0xFF242433),
      side: BorderSide.none,
      label: Text(label, style: const TextStyle(color: Colors.white)),
      onPressed: () async {
        await onTap();
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('$label done')));
        }
      },
    );
  }
}
