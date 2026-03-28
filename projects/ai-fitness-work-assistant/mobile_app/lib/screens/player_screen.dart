import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../models/history_item.dart';
import '../models/music_ui_models.dart';
import '../state/app_state.dart';

class PlayerScreen extends StatefulWidget {
  final PlaylistCardItem item;
  final AppState state;
  const PlayerScreen({super.key, required this.item, required this.state});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin;
  final AudioPlayer _player = AudioPlayer();
  bool playing = false;
  double progress = 0.36;
  String? _activeStreamUrl;
  List<String> _playlist = [];
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();
    widget.state.addListener(_onStateChange);
    _syncHistory();
  }

  @override
  void dispose() {
    _spin.dispose();
    widget.state.removeListener(_onStateChange);
    _player.dispose();
    super.dispose();
  }

  void _syncHistory() {
    final history = widget.state.musicHistory
        .map((item) => item.streamUrl)
        .whereType<String>()
        .toList();
    _playlist = history;
    final url = widget.state.lastMusicStreamUrl;
    if (url != null) {
      final idx = _playlist.indexOf(url);
      if (idx >= 0) {
        _currentIndex = idx;
      }
    }
  }

  void _onStateChange() {
    _syncHistory();
    final url = widget.state.lastMusicStreamUrl;
    if (url != null && url != _activeStreamUrl) {
      _activeStreamUrl = url;
      _playStream(url);
    }
  }

  Future<void> _playStream(String url) async {
    try {
      _activeStreamUrl = url;
      await _player.stop();
      await _player.play(UrlSource(url));
      if (!mounted) return;
      setState(() => playing = true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to play: ${error.toString()}')),
      );
    }
  }

  void _playIndex(int index) {
    if (_playlist.isEmpty) return;
    final safe =
        (index % _playlist.length + _playlist.length) % _playlist.length;
    final url = _playlist[safe];
    _currentIndex = safe;
    _playStream(url);
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.state.currentPoolName ?? widget.item.title;
    return Scaffold(
      backgroundColor: const Color(0xFF0C0C14),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Now Playing'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: RotationTransition(
                  turns: _spin,
                  child: Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Colors.cyan, Colors.deepPurple],
                      ),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      current,
                      style: const TextStyle(color: Colors.white, fontSize: 18),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        current,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.state.musicRequestStatus,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _playIndex(_currentIndex - 1),
                  icon: const Icon(Icons.skip_previous),
                ),
                FilledButton(
                  onPressed: () {
                    if (_activeStreamUrl != null) {
                      if (playing) {
                        _player.pause();
                        setState(() => playing = false);
                      } else {
                        _playStream(_activeStreamUrl!);
                      }
                    }
                  },
                  style: FilledButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(16),
                  ),
                  child: Icon(playing ? Icons.pause : Icons.play_arrow),
                ),
                IconButton(
                  onPressed: () => _playIndex(_currentIndex + 1),
                  icon: const Icon(Icons.skip_next),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
