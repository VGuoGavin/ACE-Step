import 'package:flutter/material.dart';

class GameScreen extends StatelessWidget {
  final VoidCallback onJoin;
  const GameScreen({super.key, required this.onJoin});

  final List<Map<String, String>> challenges = const [
    {
      'title': '24h Focus Sprint',
      'subtitle': 'Boost concentration to win 500 XP',
      'reward': '500 XP',
      'status': 'Live',
    },
    {
      'title': 'Weekend Warrior',
      'subtitle': 'Run or cycle for 8km across two days',
      'reward': '3c6 Prize Pool',
      'status': 'Filling Fast',
    },
    {
      'title': 'Book & Chill',
      'subtitle': 'Finish 3 reading sessions for calm badges',
      'reward': 'Reading Badge',
      'status': 'New',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0C0C14),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Game'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Challenges & Rewards',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: challenges.length,
                itemBuilder: (_, index) {
                  final challenge = challenges[index];
                  return Card(
                    color: const Color(0xFF14152A),
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                    child: ListTile(
                      title: Text(challenge['title']!),
                      subtitle: Text(challenge['subtitle']!),
                      trailing: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(challenge['reward']!,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(challenge['status']!,
                              style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        ],
                      ),
                      onTap: onJoin,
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
                backgroundColor: Colors.deepPurpleAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
