import 'package:flutter/material.dart';

import '../models/history_item.dart';
import '../state/app_state.dart';

class ScenarioCardData {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final String prompt;
  final String mood;
  final int duration;

  ScenarioCardData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.prompt,
    required this.mood,
    required this.duration,
  });
}

class HomeScreen extends StatelessWidget {
  final AppState state;
  HomeScreen({super.key, required this.state});

  final List<ScenarioCardData> scenarios = [
    ScenarioCardData(
      title: 'Running',
      subtitle: 'Energy burst with upbeat beats',
      icon: Icons.directions_run,
      accent: Colors.orangeAccent,
      prompt: 'Energetic running mix with bright synths',
      mood: 'energized',
      duration: 60,
    ),
    ScenarioCardData(
      title: 'Workout',
      subtitle: 'Strength circuit with dynamic focus',
      icon: Icons.fitness_center,
      accent: Colors.deepPurpleAccent,
      prompt: 'Powerful circuit with punchy drums',
      mood: 'driven',
      duration: 75,
    ),
    ScenarioCardData(
      title: 'Work',
      subtitle: 'Calm focus with steady tempo',
      icon: Icons.work_outline,
      accent: Colors.lightBlueAccent,
      prompt: 'Minimalist work soundtrack with soft pads',
      mood: 'focused',
      duration: 90,
    ),
    ScenarioCardData(
      title: 'Reading',
      subtitle: 'Cozy ambience for deep reading',
      icon: Icons.chrome_reader_mode,
      accent: Colors.tealAccent,
      prompt: 'Warm instrumental lounge for reading',
      mood: 'calm',
      duration: 45,
    ),
  ];

  void _startScenario(BuildContext context, ScenarioCardData scenario) {
    state.requestMusic(
      prompt: scenario.prompt,
      mode: scenario.title.toLowerCase(),
      mood: scenario.mood,
      durationSeconds: scenario.duration,
    );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${scenario.title} started')));
  }

  @override
  Widget build(BuildContext context) {
    final greeting = _greetingMessage();
    final lastHistory = state.musicHistory.isNotEmpty
        ? state.musicHistory.first
        : null;
    final summary = _buildSummaryTiles();
    return Scaffold(
      backgroundColor: const Color(0xFF0C0C14),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(
            children: [
              _buildGreetingRow(greeting),
              const SizedBox(height: 16),
              const Text(
                'Choose your scenario',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 220,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: scenarios.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, index) {
                    final scenario = scenarios[index];
                    return _buildScenarioCard(context, scenario);
                  },
                ),
              ),
              const SizedBox(height: 24),
              if (lastHistory != null) _buildContinueSection(lastHistory),
              const SizedBox(height: 20),
              _buildSummaryRow(summary),
              const SizedBox(height: 20),
              _buildRecommendationChips(),
            ],
          ),
        ),
      ),
    );
  }

  String _greetingMessage() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _buildGreetingRow(String greeting) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            greeting,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          const Text('Ready for your next scenario?'),
        ],
      ),
      CircleAvatar(
        backgroundColor: Colors.white12,
        child: const Icon(Icons.notifications_outlined),
      ),
    ],
  );

  Widget _buildScenarioCard(BuildContext context, ScenarioCardData data) {
    return GestureDetector(
      onTap: () => _startScenario(context, data),
      child: Container(
        width: 220,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [data.accent.withOpacity(0.3), data.accent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: Colors.black26,
              child: Icon(data.icon, color: Colors.white),
            ),
            const Spacer(),
            Text(
              data.title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            Text(data.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => _startScenario(context, data),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
                shape: const StadiumBorder(),
              ),
              child: const Text('Start'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContinueSection(MusicTaskHistoryItem lastHistory) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Continue',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      ElevatedButton.icon(
        onPressed: () async {
          await state.requestMusic(
            prompt: lastHistory.prompt,
            mode: 'work',
            mood: 'focused',
            durationSeconds: 60,
          );
        },
        icon: const Icon(Icons.play_arrow),
        label: Text('Resume ${lastHistory.prompt}'),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white10,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    ],
  );

  List<Map<String, String>> _buildSummaryTiles() {
    return [
      {'label': 'Sessions', 'value': '${state.musicHistory.length}'},
      {'label': 'Today focus', 'value': '42 min'},
      {'label': 'Challenges', 'value': '3 active'},
    ];
  }

  Widget _buildSummaryRow(List<Map<String, String>> tiles) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: tiles
        .map(
          (tile) => Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1F2A),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tile['label']!,
                    style: const TextStyle(color: Colors.white54),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tile['value']!,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ),
        )
        .toList(),
  );

  Widget _buildRecommendationChips() {
    final recs = [
      'Flow State Vibes',
      'Sunset Run',
      'Deep Focus',
      'Challenge Mode',
    ];
    return Wrap(
      spacing: 8,
      children: recs
          .map(
            (text) => ActionChip(
              label: Text(text),
              onPressed: () {},
              backgroundColor: const Color(0xFF1E1F2A),
              labelStyle: const TextStyle(color: Colors.white),
            ),
          )
          .toList(),
    );
  }
}
