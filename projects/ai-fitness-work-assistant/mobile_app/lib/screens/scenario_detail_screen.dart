import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../state/app_state.dart';
import '../widgets/app_cards.dart';
import '../widgets/ui_states.dart';
import 'running_session_screen.dart';
import 'scenario_data.dart';

class ScenarioDetailScreen extends StatefulWidget {
  final AppState state;
  final ScenarioCardData scenario;
  const ScenarioDetailScreen({
    super.key,
    required this.state,
    required this.scenario,
  });

  @override
  State<ScenarioDetailScreen> createState() => _ScenarioDetailScreenState();
}

class _ScenarioDetailScreenState extends State<ScenarioDetailScreen> {
  late TextEditingController _promptController;
  late double _bpm;
  late double _duration;
  bool _instrumental = true;
  bool _useCustomPrompt = false;
  bool _customizeExpanded = false;

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechInitialized = false;
  bool _isListening = false;

  @override
  void initState() {
    super.initState();
    _promptController = TextEditingController(text: widget.scenario.prompt);
    _bpm = 110;
    _duration = widget.scenario.duration.toDouble();
    unawaited(
      widget.state.activateMusicContext(
        mode: _activityType,
        mood: widget.scenario.mood,
      ),
    );
  }

  @override
  void dispose() {
    if (_isListening) {
      _speech.stop();
    }
    _promptController.dispose();
    super.dispose();
  }

  String get _effectivePrompt {
    final typed = _promptController.text.trim();
    if (_useCustomPrompt && typed.isNotEmpty) return typed;
    return widget.scenario.prompt;
  }

  String get _activityType {
    switch (widget.scenario.title.trim().toLowerCase()) {
      case 'running':
        return 'running';
      case 'reading':
        return 'reading';
      case 'work':
        return 'working';
      case 'workout':
        return 'workout';
      default:
        return 'working';
    }
  }

  bool get _isRunningScenario =>
      widget.scenario.title.trim().toLowerCase() == 'running';
  bool get _isCurrentScenarioActive =>
      widget.state.hasActiveSession &&
      (widget.state.activeSessionScenario ?? '') == widget.scenario.title;
  ScenarioSessionState get _sessionState =>
      widget.state.sessionStateFor(widget.scenario.title);

  Future<void> _requestMusic() async {
    await widget.state.requestMusic(
      prompt: _effectivePrompt,
      mode: _activityType,
      mood: widget.scenario.mood,
      bpm: _bpm.round(),
      durationSeconds: min(_duration.round(), widget.scenario.duration),
      instrumental: _instrumental,
    );
  }

  void _prepareMusic() {
    unawaited(_requestMusic());
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Music request submitted')));
  }

  Future<void> _onStartPressed() async {
    final anotherSessionActive =
        widget.state.hasActiveSession &&
        (widget.state.activeSessionScenario ?? '') != widget.scenario.title;
    if (anotherSessionActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Another session is active: ${widget.state.activeSessionScenario}. Finish it first.',
          ),
        ),
      );
      return;
    }

    widget.state.markMusicPrepared(widget.scenario.title);

    if (!_isRunningScenario) {
      _prepareMusic();
      // Non-running scenarios keep in-page flow.
      return;
    }

    await widget.state.startActivity(
      _activityType,
      scenarioTitle: widget.scenario.title,
    );
    _prepareMusic();
    await _openRunningSession();
  }

  Future<void> _onResumePressed() async {
    if (_isRunningScenario && _isCurrentScenarioActive) {
      await _openRunningSession();
      return;
    }
    if (widget.state.currentActivityId != null) return;
    await widget.state.startActivity(
      _activityType,
      scenarioTitle: widget.scenario.title,
    );
  }

  Future<void> _openRunningSession() async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RunningSessionScreen(
          state: widget.state,
          scenario: widget.scenario,
        ),
      ),
    );
  }

  Future<void> _onFinishPressed() async {
    await widget.state.stopActivity();
  }

  Future<void> _initSpeechIfNeeded() async {
    if (_speechInitialized) return;
    _speechInitialized = true;
    await _speech.initialize(onStatus: (_) {}, onError: (_) {});
  }

  Future<void> _toggleListening() async {
    if (!_customizeExpanded) return;

    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      return;
    }

    await _initSpeechIfNeeded();
    if (!mounted) return;
    if (!_speech.isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Speech recognition not available')),
      );
      return;
    }

    setState(() => _isListening = true);
    await _speech.listen(
      listenMode: stt.ListenMode.dictation,
      localeId: 'zh_CN',
      onResult: (result) {
        final words = result.recognizedWords.trim();
        if (words.isEmpty) return;
        setState(() {
          _promptController.text = words;
          _promptController.selection = TextSelection.collapsed(
            offset: words.length,
          );
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bool activityLive = widget.state.currentActivityId != null;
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
          const SizedBox(height: 16),
          _buildDefaultMusicSettings(),
          const SizedBox(height: 8),
          _buildCustomizeSection(),
          const SizedBox(height: 20),
          _buildActionBar(),
          const SizedBox(height: 20),
          if (widget.state.musicRequestInProgress)
            const LoadingStateView(label: 'Music generation in progress'),
          if (!widget.state.musicRequestInProgress &&
              (widget.state.musicRequestStatus.toLowerCase().contains(
                    'error',
                  ) ||
                  widget.state.musicRequestStatus.toLowerCase().contains(
                    'failed',
                  ) ||
                  widget.state.musicRequestStatus.toLowerCase().contains(
                    'cancelled',
                  )))
            ErrorStateView(
              subtitle: widget.state.musicRequestStatus,
              onRetry: _prepareMusic,
            ),
          if (!activityLive && !_sessionState.finished)
            const PermissionStateView(permissionName: 'Location / Microphone'),
          const SizedBox(height: 12),
          if (_sessionState.finished) _buildCompletionSummary(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            widget.scenario.accent.withOpacity(0.4),
            widget.scenario.accent,
          ],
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
          Text(
            widget.scenario.title,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          Text(
            widget.scenario.subtitle,
            style: const TextStyle(color: Colors.white70),
          ),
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
      onGenerate: _prepareMusic,
    );
  }

  Widget _buildDefaultMusicSettings() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Default music',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            widget.scenario.prompt,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            title: const Text('Instrumental only'),
            value: _instrumental,
            onChanged: (value) => setState(() => _instrumental = value),
            activeThumbColor: widget.scenario.accent,
          ),
        ],
      ),
    );
  }

  Widget _buildCustomizeSection() {
    return ExpansionTile(
      initiallyExpanded: false,
      onExpansionChanged: (expanded) {
        setState(() {
          _customizeExpanded = expanded;
          _useCustomPrompt = expanded;
          if (!expanded) {
            _promptController.text = widget.scenario.prompt;
            if (_isListening) {
              _speech.stop();
              _isListening = false;
            }
          }
        });
      },
      leading: Icon(Icons.tune, color: widget.scenario.accent),
      title: const Text('Customize'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: TextField(
            controller: _promptController,
            maxLines: 4,
            decoration: InputDecoration(
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              labelText: 'Describe the soundtrack you want',
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(
            children: [
              IconButton(
                tooltip: _isListening ? 'Stop voice input' : 'Voice input',
                onPressed: _toggleListening,
                icon: Icon(
                  _isListening ? Icons.mic : Icons.mic_none,
                  color: widget.scenario.accent,
                ),
              ),
              Expanded(
                child: Text(
                  _isListening ? 'Listening...' : 'Tap mic and speak',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: _buildQuickTags(),
        ),
      ],
    );
  }

  Widget _buildQuickTags() {
    final tagsByScenario = {
      'Running': ['Energetic', 'Motivational', 'Fast tempo'],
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
              onPressed: () => setState(
                () => _promptController.text = '$tag ${_promptController.text}',
              ),
            ),
          )
          .toList(),
    );
  }

  // ignore: unused_element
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

  // ignore: unused_element
  Widget _buildInstrumentalToggle() {
    return SwitchListTile(
      title: const Text('Instrumental only'),
      value: _instrumental,
      onChanged: (value) => setState(() => _instrumental = value),
      activeThumbColor: widget.scenario.accent,
    );
  }

  // Removed session/progress/distance UI in favor of Start/Resume/Finish actions.
  // ignore: unused_element
  Widget _buildActivityStatus() => const SizedBox.shrink();

  // ignore: unused_element
  Widget _metric(String label, String value) => Expanded(
    child: Padding(
      padding: const EdgeInsets.only(right: 8),
      child: MetricCard(label: label, value: value),
    ),
  );

  Widget _buildActionBar() {
    final activityLive = widget.state.currentActivityId != null;
    final runningSessionLinkVisible =
        _isRunningScenario && _isCurrentScenarioActive;

    if (runningSessionLinkVisible) {
      return Row(
        children: [
          Expanded(
            child: FilledButton(
              onPressed: _openRunningSession,
              child: const Text('Open Running Session'),
            ),
          ),
        ],
      );
    }

    if (_sessionState.finished) {
      return Row(
        children: [
          Expanded(
            child: FilledButton(
              onPressed: () async {
                widget.state.resetScenarioSession(widget.scenario.title);
                await _onStartPressed();
              },
              child: const Text('Start'),
            ),
          ),
        ],
      );
    }

    // Spec: Start -> becomes Resume -> shows Resume + Finish.
    if (!activityLive) {
      if (!_sessionState.musicPrepared) {
        return Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: _onStartPressed,
                child: const Text('Start'),
              ),
            ),
          ],
        );
      }

      return Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _onResumePressed,
              child: const Text('Resume'),
            ),
          ),
        ],
      );
    }

    // If another scenario is active, disable controls here.
    if ((widget.state.activeSessionScenario ?? '') != widget.scenario.title) {
      return Row(
        children: [
          Expanded(
            child: FilledButton(
              onPressed: null,
              child: Text(
                'In session: ${widget.state.activeSessionScenario}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: _onResumePressed,
            child: const Text('Resume'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            onPressed: _onFinishPressed,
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
          const Text(
            'Completion summary',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text('${widget.scenario.title} session saved successfully.'),
          const SizedBox(height: 4),
          Text('Music status: ${widget.state.musicRequestStatus}'),
        ],
      ),
    );
  }
}
