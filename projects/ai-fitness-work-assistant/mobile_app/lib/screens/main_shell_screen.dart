import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../state/app_state.dart';
import 'chat_screen.dart';
import 'game_screen.dart';
import 'home_screen.dart';
import 'me_screen.dart';

class MainShellScreen extends StatefulWidget {
  final AppState state;
  const MainShellScreen({super.key, required this.state});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(state: widget.state),
      GameScreen(onJoin: () => widget.state.queueMusic()),
      ChatScreen(state: widget.state),
      MeScreen(state: widget.state),
    ];

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      body: Stack(
        children: [
          pages[index],
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 80),
              child: FloatingPlayer(state: widget.state),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: scheme.surfaceContainer,
          indicatorColor: scheme.primary.withOpacity(0.16),
          labelTextStyle: MaterialStateProperty.resolveWith(
            (states) => const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (value) async {
            setState(() => index = value);
            if (value == 3) {
              await widget.state.refreshHistory();
            }
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined),
              selectedIcon: Icon(Icons.emoji_events),
              label: 'Game',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: 'Chat',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Me',
            ),
          ],
        ),
      ),
    );
  }
}

class FloatingPlayer extends StatefulWidget {
  final AppState state;
  const FloatingPlayer({super.key, required this.state});

  @override
  State<FloatingPlayer> createState() => _FloatingPlayerState();
}

class _FloatingPlayerState extends State<FloatingPlayer> {
  final AudioPlayer _player = AudioPlayer();
  int _currentIndex = -1;
  bool _isPlaying = false;
  StreamSubscription<void>? _completionSub;

  @override
  void initState() {
    super.initState();
    _completionSub = _player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() => _isPlaying = false);
    });
    widget.state.addListener(_onHistoryUpdate);
    _onHistoryUpdate();
  }

  @override
  void dispose() {
    _completionSub?.cancel();
    widget.state.removeListener(_onHistoryUpdate);
    _player.dispose();
    super.dispose();
  }

  void _onHistoryUpdate() {
    final history = widget.state.musicHistory;
    if (history.isEmpty) {
      return;
    }
    if (_currentIndex >= history.length) {
      _currentIndex = history.length - 1;
    }
    if (_currentIndex == -1) {
      _currentIndex = history.length - 1;
    }
    setState(() {});
  }

  Future<void> _playIndex(int index) async {
    final history = widget.state.musicHistory;
    if (index < 0 || index >= history.length) return;
    final item = history[index];
    final url = item.streamUrl;
    if (url == null) return;
    final resolved = _resolveStreamUrl(url);
    try {
      await _player.stop();
      await _player.play(UrlSource(resolved));
      if (!mounted) return;
      setState(() {
        _currentIndex = index;
        _isPlaying = true;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Playback unavailable right now.')), 
      );
    }
  }

  String _resolveStreamUrl(String url) => url.replaceFirst('host.docker.internal', '127.0.0.1');

  @override
  Widget build(BuildContext context) {
    final history = widget.state.musicHistory;
    if (history.isEmpty) return const SizedBox();
    final current = _currentIndex >= 0 && _currentIndex < history.length
        ? history[_currentIndex]
        : history.last;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 12,
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              current.prompt,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white),
            ),
          ),
          IconButton(
            onPressed: () => _playIndex((_currentIndex - 1 + history.length) % history.length),
            icon: const Icon(Icons.skip_previous, color: Colors.white70),
          ),
          IconButton(
            onPressed: () {
              if (_isPlaying) {
                _player.pause();
                setState(() => _isPlaying = false);
              } else {
                _playIndex(_currentIndex);
              }
            },
            icon: Icon(
              _isPlaying ? Icons.pause_circle : Icons.play_circle,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          IconButton(
            onPressed: () => _playIndex((_currentIndex + 1) % history.length),
            icon: const Icon(Icons.skip_next, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}
