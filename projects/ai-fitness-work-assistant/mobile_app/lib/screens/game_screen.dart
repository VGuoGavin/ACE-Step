import 'package:flutter/material.dart';

import 'challenge_detail_screen.dart';
import 'create_challenge_screen.dart';
import '../widgets/ui_states.dart';

class GameScreen extends StatelessWidget {
  final VoidCallback onJoin;
  const GameScreen({super.key, required this.onJoin});

  final List<Map<String, String>> challenges = const [
    {
      'title': '24h Focus Sprint',
      'subtitle': 'Boost concentration to win 500 XP',
      'reward': '500 XP',
      'status': 'Live',
      'type': 'Work',
      'participants': '124',
      'timeLeft': '11h 24m',
    },
    {
      'title': 'Weekend Warrior',
      'subtitle': 'Run or cycle for 8km across two days',
      'reward': '\$300 Prize Pool',
      'status': 'Filling Fast',
      'type': 'Running',
      'participants': '82',
      'timeLeft': '1d 5h',
    },
    {
      'title': 'Book & Chill',
      'subtitle': 'Finish 3 reading sessions for calm badges',
      'reward': 'Reading Badge',
      'status': 'New',
      'type': 'Reading',
      'participants': '47',
      'timeLeft': '2d 9h',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tabs = ['All', 'Running', 'Workout', 'Reading', 'Work'];
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Game'),
        actions: [
          IconButton(onPressed: () {}, icon: const Icon(Icons.search)),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CreateChallengeScreen()),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Create'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 34,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: tabs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => Chip(
                  label: Text(tabs[i]),
                  backgroundColor: i == 0
                      ? scheme.primary.withOpacity(0.16)
                      : scheme.surfaceContainer,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: challenges.isEmpty
                  ? const EmptyStateView(
                      title: 'No active challenges',
                      subtitle:
                          'Create a new event and start community engagement.',
                    )
                  : ListView.builder(
                      itemCount: challenges.length,
                      itemBuilder: (_, index) {
                        final challenge = challenges[index];
                        return Card(
                          color: scheme.surfaceContainer,
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Chip(label: Text(challenge['type']!)),
                                    const Spacer(),
                                    Text(
                                      challenge['status']!,
                                      style: TextStyle(
                                        color: scheme.primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  challenge['title']!,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 17,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(challenge['subtitle']!),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    _metric(
                                      context,
                                      'Prize',
                                      challenge['reward']!,
                                    ),
                                    _metric(
                                      context,
                                      'Participants',
                                      challenge['participants']!,
                                    ),
                                    _metric(
                                      context,
                                      'Remaining',
                                      challenge['timeLeft']!,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: FilledButton(
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => ChallengeDetailScreen(
                                          challenge: challenge,
                                          onJoin: onJoin,
                                        ),
                                      ),
                                    ),
                                    child: const Text('Join'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: onJoin,
              icon: const Icon(Icons.emoji_events_outlined),
              label: const Text('Join featured challenge'),
              style: ElevatedButton.styleFrom(
                backgroundColor: scheme.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(BuildContext context, String label, String value) => Expanded(
    child: Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    ),
  );
}
