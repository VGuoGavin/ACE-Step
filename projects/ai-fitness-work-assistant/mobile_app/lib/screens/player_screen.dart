import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/music_ui_models.dart';

class PlayerScreen extends StatefulWidget {
  final PlaylistCardItem item;
  const PlayerScreen({super.key, required this.item});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin;
  bool playing = true;
  double progress = 0.36;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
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
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  onPressed: () {},
                  icon: const Icon(Icons.skip_previous_rounded, size: 36),
                ),
                FilledButton(
                  onPressed: () => setState(() => playing = !playing),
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
                  onPressed: () {},
                  icon: const Icon(Icons.skip_next_rounded, size: 36),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
