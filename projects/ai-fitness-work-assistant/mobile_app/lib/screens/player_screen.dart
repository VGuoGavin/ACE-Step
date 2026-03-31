import 'dart:async';

import 'package:flutter/material.dart';

import '../models/music_ui_models.dart';
import '../state/app_state.dart';
import '../state/global_music_player.dart';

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
  late final GlobalMusicPlayer _globalMusic;
  bool _stateListenerAttached = false;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();
    _globalMusic = widget.state.globalMusic;
    widget.state.addListener(_onStateChange);
    _stateListenerAttached = true;
  }

  @override
  void dispose() {
    if (_stateListenerAttached) {
      widget.state.removeListener(_onStateChange);
    }
    _spin.dispose();
    super.dispose();
  }

  void _onStateChange() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _playDefaultQueue() async {
    await widget.state.playDefaultPoolMusic();
  }

  @override
  Widget build(BuildContext context) {
    final queue = _globalMusic.queue;
    final hasQueue = queue.isNotEmpty;
    final currentItem = _globalMusic.currentItem;
    final title = widget.state.currentPoolName ?? widget.item.title;
    final trackLabel = hasQueue
        ? '${_globalMusic.currentIndex + 1} / ${queue.length}'
        : '';
    final prompt = currentItem?.prompt ?? '';
    final isPlaying = hasQueue && _globalMusic.playing;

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
                      title,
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
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      if (trackLabel.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          trackLabel,
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (prompt.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          prompt,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        widget.state.musicRequestStatus,
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: hasQueue
                      ? () => unawaited(_globalMusic.skipPrevious())
                      : null,
                  icon: const Icon(Icons.skip_previous),
                ),
                FilledButton(
                  onPressed: hasQueue
                      ? () => unawaited(_globalMusic.togglePlayPause())
                      : () => unawaited(_playDefaultQueue()),
                  style: FilledButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(16),
                  ),
                  child: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
                ),
                IconButton(
                  onPressed: hasQueue
                      ? () => unawaited(_globalMusic.skipNext())
                      : null,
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
