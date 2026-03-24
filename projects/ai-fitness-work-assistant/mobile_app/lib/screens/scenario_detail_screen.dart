import 'dart:math';

import 'package:flutter/material.dart';

import '../state/app_state.dart';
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

  void _generate() {
    widget.state.requestMusic(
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
    return Scaffold(
      backgroundColor: const Color(0xFF0C0C14),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(widget.scenario.title),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildHeader(),
          const SizedBox(height: 20),
          _buildEditor(),
          const SizedBox(height: 24),
          _buildSliders(),
          const SizedBox(height: 20),
          _buildInstrumentalToggle(),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _generate,
            style: ElevatedButton.styleFrom(
              backgroundColor: widget.scenario.accent,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            child: const Text('Customize & Generate', style: TextStyle(fontSize: 16)),
          ),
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

  Widget _buildEditor() {
    return TextField(
      controller: _promptController,
      maxLines: 5,
      decoration: InputDecoration(
        filled: true,
        fillColor: const Color(0xFF1A1C2B),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        labelText: 'Describe the feel you want',
      ),
      style: const TextStyle(color: Colors.white),
    );
  }

  Widget _buildSliders() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('BPM: ${_bpm.round()}', style: const TextStyle(color: Colors.white70)),
        Slider(
          value: _bpm,
          min: 80,
          max: 150,
          divisions: 70,
          activeColor: widget.scenario.accent,
          onChanged: (value) => setState(() => _bpm = value),
        ),
        const SizedBox(height: 12),
        Text('Duration: ${_duration.round()}s', style: const TextStyle(color: Colors.white70)),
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
}
