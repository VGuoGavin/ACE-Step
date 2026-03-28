import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../models/music_ui_models.dart';
import '../models/music_task_history_item.dart';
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
  List<MusicTaskHistoryItem> _history = [];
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
    final history = widget.state.musicHistory;
    if (history.isEmpty) {
      _history = [];
      return;
    }
    _history = history;
    final currentUrl = widget.state.lastMusicStreamUrl;
    if (currentUrl != null) {
      final idx = history.indexWhere((item) => item.streamUrl == currentUrl);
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
      setState(() {
        playing = true;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to play: ${error.toString()}')),
      );
    }
  }

  void _playIndex(int index) {
    if (_history.isEmpty) return;
    final safeIndex =
        (index % _history.length + _history.length) % _history.length;
    final entry = _history[safeIndex];
    final url = entry.streamUrl;
    if (url == null) return;
    _currentIndex = safeIndex;
    _playStream(url);
  }

  @override
  Widget build(BuildContext context) {
    if (!playing) {
      _spin.stop(canceled: false);
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Now Playing'),
        backgroundColor: Colors.transparent,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const SizedBox(height: 12),
            AnimatedBuilder(
              animation: _spin,
              builder: (_, child) {
                return Transform.rotate(
                  angle: _spin.value * 2 * math.pi,
                  child: child,
                );
              },
              child: Container(
                width: 280,
                height: 280,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF47306E), Color(0xFF223A8F)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 20,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.network(widget.item.coverUrl, fit: BoxFit.cover),
                ),
              ),
            ),
            const SizedBox(height: 30),
            Text(
              widget.item.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              widget.item.subtitle,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 20),
            Slider(
              value: progress,
              onChanged: (v) => setState(() => progress = v),
            ),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('1:28', style: TextStyle(color: Colors.white60)),
                Text('3:52', style: TextStyle(color: Colors.white60)),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.state.currentPoolName ?? widget.item.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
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
                  onPressed: () => _playIndex(
                    widget.state.musicHistory.isEmpty
                        ? 0
                        : (widget.state.musicHistory.length - 1),
                  ),
                  icon: const Icon(Icons.skip_previous_rounded, size: 32),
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
                    padding: const EdgeInsets.all(18),
                  ),
                  child: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 32,
                  ),
                ),
                IconButton(
                  onPressed: () => _playIndex(0),
                  icon: const Icon(Icons.skip_next_rounded, size: 32),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
