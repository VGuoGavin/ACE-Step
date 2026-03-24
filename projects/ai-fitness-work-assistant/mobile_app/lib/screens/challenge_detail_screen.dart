import 'package:flutter/material.dart';

class ChallengeDetailScreen extends StatelessWidget {
  final Map<String, String> challenge;
  final VoidCallback onJoin;

  const ChallengeDetailScreen({
    super.key,
    required this.challenge,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(challenge['title'] ?? 'Challenge')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Chip(label: Text(challenge['type'] ?? 'General')),
                    const Spacer(),
                    Text(
                      challenge['reward'] ?? 'Reward',
                      style: TextStyle(
                        color: scheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  challenge['subtitle'] ?? 'Challenge details',
                  style: const TextStyle(fontSize: 15),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text('Rules', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text('1. Complete the objective within the countdown.'),
          const Text('2. Upload your session logs automatically via app.'),
          const Text('3. Rewards are distributed to qualified participants.'),
          const SizedBox(height: 16),
          const Text(
            'Eligibility & timeline',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _infoRow('Participants', challenge['participants'] ?? '0'),
          _infoRow('Remaining', challenge['timeLeft'] ?? '--'),
          _infoRow('Sponsor', 'AFWA Community'),
          const SizedBox(height: 16),
          const Text(
            'Discussion',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _commentCard('RookieFan', 'I am in, this one is super motivating.'),
          _commentCard('FocusNinja', 'Prize split looks clear and fair.'),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onJoin,
            icon: const Icon(Icons.emoji_events),
            label: const Text('Join challenge'),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        SizedBox(width: 110, child: Text(label)),
        Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
      ],
    ),
  );

  Widget _commentCard(String name, String content) => Card(
    child: ListTile(
      leading: CircleAvatar(child: Text(name[0])),
      title: Text(name),
      subtitle: Text(content),
      trailing: const Icon(Icons.favorite_border),
    ),
  );
}
