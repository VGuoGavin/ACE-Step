import 'dart:math';

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../widgets/app_cards.dart';
import '../widgets/ui_states.dart';
import 'scenario_data.dart';

class ScenarioDetailScreen extends StatefulWidget {
  final AppState state;
  final ScenarioCardData scenario;
  const ScenarioDetailScreen({super.key, required this.state, required this.scenario});

  @override
  State<ScenarioDetailScreen> createState() => _ScenarioDetailScreenState();
}

class _ScenarioDetailScreenState extends State<ScenarioDetailScreen> {
  late TextEditingController _promptController;
  late double _bpm;
  late double _duration;
  bool _instrumental = true;
  bool _sessionLive = false;
  bool _sessionFinished = false;

  @override
  void initState() {
    super.initState();
    _promptController = TextEditingController(text: widget.scenario.prompt);
    _bpm = 110;
    _duration = widget.scenario.duration.toDouble();
  }

  @override
  void dispose() {
    _promptController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    await widget.state.requestMusic(
      prompt: _promptController.text.trim(),
      mode: widget.scenario.title.toLowerCase(),
      mood: widget.scenario.mood,
      bpm: _bpm.round(),
      durationSeconds: _duration.round(),
      instrumental: _instrumental,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Generation queued')), 
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(widget.scenario.title),
        actions: [
          IconButton(onPressed: () {}, icon: const Icon(Icons.more_horiz)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildHeader(),
          const SizedBox(height: 20),
          _buildNowPlaying(),
          const SizedBox(height: 24),
          _buildEditor(),
          const SizedBox(height: 12),
          _buildQuickTags(),
          const SizedBox(height: 24),
          _buildSliders(),
          const SizedBox(height: 20),
          _buildActivityStatus(),
          const SizedBox(height: 20),
          _buildInstrumentalToggle(),
          const SizedBox(height: 20),
          _buildActionBar(),
          const SizedBox(height: 20),
          if (widget.state.musicRequestInProgress)
            const LoadingStateView(label: 'Music generation in progress'),
          if (!widget.state.musicRequestInProgress &&
              widget.state.musicRequestStatus.toLowerCase().startsWith('error'))
            ErrorStateView(
              subtitle: widget.state.musicRequestStatus,
              onRetry: _generate,
            ),
          if (!_sessionLive && !_sessionFinished)
            const PermissionStateView(permissionName: 'Location / Microphone'),
          const SizedBox(height: 12),
          if (_sessionFinished) _buildCompletionSummary(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [widget.scenario.accent.withOpacity(0.4), widget.scenario.accent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(widget.scenario.icon, color: Colors.white, size: 30),
              Text('Scenario', style: TextStyle(color: Colors.white70)),
            ],
          ),
          const SizedBox(height: 10),
          Text(widget.scenario.title,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Colors.white)),
          Text(widget.scenario.subtitle, style: const TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _buildNowPlaying() {
    final status = widget.state.musicRequestInProgress
        ? 'Generating...'
        : widget.state.musicRequestStatus;
    return AIMusicCard(
      title: 'AI Music Module',
      subtitle: status,
      onGenerate: _generate,
    );
  }

  Widget _buildEditor() {
    return TextField(
      controller: _promptController,
      maxLines: 4,
      decoration: InputDecoration(
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        labelText: 'Describe the soundtrack you want',
      ),
    );
  }

  Widget _buildQuickTags() {
    final tagsByScenario = {
      'Running': ['Energetic', 'Motivational', 'Fast BPM'],
      'Workout': ['HIIT', 'Strength', 'Cardio', 'Bass'],
      'Work': ['Deep Focus', 'Pomodoro', 'Calm'],
      'Reading': ['Piano', 'Ambient', 'Nature', 'White Noise'],
    };
    final tags = tagsByScenario[widget.scenario.title] ?? const ['Focus'];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: tags
          .map(
            (tag) => ActionChip(
              label: Text(tag),
              onPressed: () => setState(() => _promptController.text = '$tag ${_promptController.text}'),
            ),
          )
          .toList(),
    );
  }

  Widget _buildSliders() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('BPM: ${_bpm.round()}'),
        Slider(
          value: _bpm,
          min: 80,
          max: 150,
          divisions: 70,
          activeColor: widget.scenario.accent,
          onChanged: (value) => setState(() => _bpm = value),
        ),
        const SizedBox(height: 12),
        Text('Duration: ${_duration.round()}s'),
        Slider(
          value: _duration,
          min: 30,
          max: 120,
          divisions: 18,
          activeColor: widget.scenario.accent,
          onChanged: (value) => setState(() => _duration = value),
        ),
      ],
    );
  }

  Widget _buildInstrumentalToggle() {
    return SwitchListTile(
      title: const Text('Instrumental only'),
      value: _instrumental,
      onChanged: (value) => setState(() => _instrumental = value),
      activeColor: widget.scenario.accent,
    );
  }

  Widget _buildActivityStatus() {
    final random = Random();
    final metricA = widget.scenario.title == 'Running'
        ? '${(2 + random.nextDouble() * 5).toStringAsFixed(1)} km'
        : '${15 + random.nextInt(35)} min';
    final metricB = widget.scenario.title == 'Running'
        ? '${(4 + random.nextDouble() * 3).toStringAsFixed(1)} m/km'
        : '${40 + random.nextInt(55)}%';
    return Row(
      children: [
        _metric('Session', _sessionLive ? 'Live' : 'Ready'),
        _metric('Progress', metricB),
        _metric(
          widget.scenario.title == 'Running' ? 'Distance' : 'Duration',
          metricA,
        ),
      ],
    );
  }

  Widget _metric(String label, String value) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(right: 8),
      child: MetricCard(label: label, value: value),
    ),
  );

  Widget _buildActionBar() {
    return Row(
      children: [
        Expanded(
          child: FilledButton(
            onPressed: () => setState(() {
              _sessionLive = true;
              _sessionFinished = false;
            }),
            child: const Text('Start'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            onPressed: _sessionLive
                ? () => setState(() => _sessionLive = false)
                : null,
            child: Text(_sessionLive ? 'Pause' : 'Resume'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            onPressed: () => setState(() {
              _sessionLive = false;
              _sessionFinished = true;
            }),
            child: const Text('Finish'),
          ),
        ),
      ],
    );
  }

  Widget _buildCompletionSummary() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Completion summary', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('${widget.scenario.title} session saved successfully.'),
          const SizedBox(height: 4),
          Text('Music status: ${widget.state.musicRequestStatus}'),
        ],
      ),
    );
  }
}
