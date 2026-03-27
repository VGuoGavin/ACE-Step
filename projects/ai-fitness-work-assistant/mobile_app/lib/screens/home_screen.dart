import 'package:flutter/material.dart';

import '../models/history_item.dart';
import '../state/app_state.dart';
import 'scenario_data.dart';
import 'scenario_detail_screen.dart';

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

  void _openScenario(BuildContext context, ScenarioCardData scenario) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ScenarioDetailScreen(state: state, scenario: scenario),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final greeting = _greetingMessage();
    final scheme = Theme.of(context).colorScheme;
    final lastHistory = state.musicHistory.isNotEmpty
        ? state.musicHistory.first
        : null;
    final summary = _buildSummaryTiles();
    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(
            children: [
              _buildGreetingRow(greeting),
              const SizedBox(height: 16),
              Text(
                'Choose your scenario',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              GridView.builder(
                itemCount: scenarios.length,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 240,
                ),
                itemBuilder: (_, index) =>
                    _buildScenarioCard(context, scenarios[index]),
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
      onTap: () => _openScenario(context, data),
      child: Container(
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
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            Text(
              data.subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 4),
            Text(
              'Default: ${data.prompt}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonal(
                onPressed: () => _openScenario(context, data),
                style: FilledButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.black26,
                  shape: const StadiumBorder(),
                ),
                child: const Text('Start'),
              ),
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
