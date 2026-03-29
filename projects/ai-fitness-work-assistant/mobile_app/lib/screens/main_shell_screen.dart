import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../models/music_ui_models.dart';
import '../state/app_state.dart';
import 'chat_screen.dart';
import 'game_screen.dart';
import 'home_screen.dart';
import 'me_screen.dart';
import 'player_screen.dart';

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
          Positioned.fill(child: FloatingPlayer(state: widget.state)),
        ],
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: scheme.surfaceContainer,
          indicatorColor: scheme.primary.withOpacity(0.16),
          labelTextStyle: WidgetStateProperty.resolveWith(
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
  Offset? _position;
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
      if (_isPlaying) {
        _player.stop();
        _isPlaying = false;
      }
      return;
    }
    if (_currentIndex >= history.length) {
      _currentIndex = history.length - 1;
    }
    if (_currentIndex == -1) {
      _currentIndex = history.length - 1;
    }
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    final isBuilding =
        phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.transientCallbacks;
    if (isBuilding) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {});
      });
      return;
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

  String _resolveStreamUrl(String url) =>
      url.replaceFirst('host.docker.internal', '127.0.0.1');

  void _openDefaultPlayer(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PlayerScreen(item: kDefaultPoolPlaylist, state: widget.state),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final history = widget.state.musicHistory;
    final signedIn = widget.state.session != null;
    final canOpenPool = signedIn && history.isEmpty;
    return IgnorePointer(
      ignoring: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const playerWidth = 164.0;
          const playerHeight = 58.0;
          const edgePadding = 12.0;
          _position ??= Offset(
            (constraints.maxWidth - playerWidth) / 2,
            constraints.maxHeight - playerHeight - 110,
          );

          final maxX = (constraints.maxWidth - playerWidth - edgePadding).clamp(
            edgePadding,
            double.infinity,
          );
          final maxY = (constraints.maxHeight - playerHeight - edgePadding)
              .clamp(edgePadding, double.infinity);
          _position = Offset(
            _position!.dx.clamp(edgePadding, maxX),
            _position!.dy.clamp(edgePadding, maxY),
          );

          return Stack(
            children: [
              Positioned(
                left: _position!.dx,
                top: _position!.dy,
                child: GestureDetector(
                  onPanUpdate: (details) {
                    setState(() {
                      _position = Offset(
                        _position!.dx + details.delta.dx,
                        _position!.dy + details.delta.dy,
                      );
                    });
                  },
                  child: Container(
                    width: playerWidth,
                    height: playerHeight,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.25),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: signedIn && history.isEmpty
                                  ? () => _openDefaultPlayer(context)
                                  : null,
                              borderRadius: BorderRadius.circular(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    history.isNotEmpty &&
                                            _currentIndex >= 0 &&
                                            _currentIndex < history.length
                                        ? history[_currentIndex].prompt
                                        : signedIn
                                            ? 'Music pool · tap play or here'
                                            : 'Sign in for music',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  if (widget.state.currentPoolName != null)
                                    Text(
                                      widget.state.currentPoolName!,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: history.isEmpty
                              ? null
                              : () => _playIndex(
                                  (_currentIndex - 1 + history.length) %
                                      history.length,
                                ),
                          icon: const Icon(Icons.skip_previous),
                        ),
                        IconButton(
                          onPressed: history.isEmpty
                              ? (canOpenPool
                                    ? () => _openDefaultPlayer(context)
                                    : null)
                              : () {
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
                            size: 34,
                          ),
                        ),
                        IconButton(
                          onPressed: history.isEmpty
                              ? null
                              : () => _playIndex(
                                  (_currentIndex + 1) % history.length,
                                ),
                          icon: const Icon(Icons.skip_next),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
