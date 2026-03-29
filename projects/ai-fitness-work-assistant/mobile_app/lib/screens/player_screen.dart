import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../models/history_item.dart';
import '../models/music_ui_models.dart';
import '../state/app_state.dart';
import '../state/pool_session_filters.dart';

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
  List<MusicTaskHistoryItem> _items = [];
  List<String> _playlist = [];
  int _currentIndex = 0;
  bool _didInitialPlay = false;
  bool _loadedFromPool = false;
  bool _stateListenerAttached = false;
  /// Tracks which pool filter set is loaded; used when [kDefaultPoolPlaylist] reacts to session changes.
  String _poolFilterKey = '';

  bool get _explicitPlaylist =>
      widget.item.poolScenario != null || widget.item.poolMood != null;

  /// Default card (no scenario/mood on item): follow session mapping or unfiltered pool.
  bool get _dynamicPlaylist => !_explicitPlaylist;

  ({String? scenario, String? mood}) _effectivePoolFilters() {
    if (_explicitPlaylist) {
      return (scenario: widget.item.poolScenario, mood: widget.item.poolMood);
    }
    final mapped =
        poolFiltersForActiveScenario(widget.state.activeSessionScenario);
    if (mapped != null) {
      return (scenario: mapped.scenario, mood: mapped.mood);
    }
    return (scenario: null, mood: null);
  }

  String _filterKey(({String? scenario, String? mood}) f) {
    final s = f.scenario ?? '';
    final m = f.mood ?? '';
    if (s.isEmpty && m.isEmpty) return 'default';
    return '$s|$m';
  }

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    )..repeat();
    // Do NOT addListener yet: avoid race where notifyListeners runs _maybeStartInitialPlayback
    // with stale single-track history before pool list is loaded (locks _didInitialPlay).
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    final token = widget.state.session?.accessToken;

    if (token != null) {
      final filters = _effectivePoolFilters();
      try {
        final list = await widget.state.fetchMusicPoolTracks(
          scenario: filters.scenario,
          mood: filters.mood,
        );
        final withUrl = list
            .where((e) => e.streamUrl != null && e.streamUrl!.isNotEmpty)
            .toList();
        if (!mounted) return;
        if (withUrl.isNotEmpty) {
          setState(() {
            _loadedFromPool = true;
            _items = withUrl;
            _playlist = withUrl.map((e) => e.streamUrl!).toList();
            _currentIndex = 0;
            _didInitialPlay = false;
            _poolFilterKey = _filterKey(filters);
          });
          _maybeStartInitialPlayback();
          if (mounted) {
            widget.state.addListener(_onPlaylistDataChange);
            _stateListenerAttached = true;
          }
          return;
        }
      } catch (_) {
        // fall through to history
      }
    }

    if (!mounted) return;
    setState(() {
      _loadedFromPool = false;
      _syncHistory();
      _didInitialPlay = false;
    });
    _maybeStartInitialPlayback();
    if (mounted) {
      widget.state.addListener(_onPlaylistDataChange);
      _stateListenerAttached = true;
    }
  }

  Future<void> _reloadPoolForCurrentFilters() async {
    final token = widget.state.session?.accessToken;
    if (token == null || !_dynamicPlaylist || !mounted) return;
    final filters = _effectivePoolFilters();
    final newKey = _filterKey(filters);
    if (newKey == _poolFilterKey) return;
    try {
      final list = await widget.state.fetchMusicPoolTracks(
        scenario: filters.scenario,
        mood: filters.mood,
      );
      final withUrl = list
          .where((e) => e.streamUrl != null && e.streamUrl!.isNotEmpty)
          .toList();
      if (!mounted || withUrl.isEmpty) return;
      setState(() {
        _loadedFromPool = true;
        _items = withUrl;
        _playlist = withUrl.map((e) => e.streamUrl!).toList();
        _currentIndex = 0;
        _didInitialPlay = false;
        _poolFilterKey = newKey;
      });
      _maybeStartInitialPlayback();
    } catch (_) {}
  }

  @override
  void dispose() {
    _spin.dispose();
    if (_stateListenerAttached) {
      widget.state.removeListener(_onPlaylistDataChange);
    }
    _player.dispose();
    super.dispose();
  }

  /// Pool list is fixed for featured playlists; default playlist follows session.
  void _onPlaylistDataChange() {
    if (!mounted) return;
    if (_loadedFromPool && _dynamicPlaylist) {
      final filters = _effectivePoolFilters();
      final key = _filterKey(filters);
      if (key != _poolFilterKey) {
        unawaited(_reloadPoolForCurrentFilters());
      }
      setState(() {});
      return;
    }
    if (_loadedFromPool) {
      setState(() {});
      return;
    }
    setState(_syncHistory);
    _maybeStartInitialPlayback();
  }

  void _syncHistory() {
    if (_loadedFromPool) {
      if (_playlist.isEmpty) return;
      if (_currentIndex >= _playlist.length) {
        _currentIndex = _playlist.length - 1;
      }
      if (_currentIndex < 0) {
        _currentIndex = 0;
      }
      return;
    }
    _items = widget.state.musicHistory
        .where((e) => e.streamUrl != null && e.streamUrl!.isNotEmpty)
        .toList();
    _playlist = _items.map((e) => e.streamUrl!).toList();

    if (_playlist.isEmpty) return;

    if (_currentIndex >= _playlist.length) {
      _currentIndex = _playlist.length - 1;
    }
    if (_currentIndex < 0) {
      _currentIndex = 0;
    }
  }

  void _maybeStartInitialPlayback() {
    if (_didInitialPlay || _playlist.isEmpty) return;

    if (!_loadedFromPool) {
      final globalLast = widget.state.lastMusicStreamUrl;
      if (globalLast != null) {
        final idx = _indexOfResolved(globalLast);
        if (idx >= 0) {
          _currentIndex = idx;
        }
      }
    }

    _didInitialPlay = true;
    final initialUrl = _items.isNotEmpty
        ? _playbackUrlForItem(_items[_currentIndex])
        : _resolveStreamUrl(_playlist[_currentIndex]);
    unawaited(_playStream(initialUrl));
  }

  int _indexOfResolved(String url) {
    final want = _resolveStreamUrl(url);
    for (var i = 0; i < _playlist.length; i++) {
      if (_resolveStreamUrl(_playlist[i]) == want) return i;
    }
    return -1;
  }

  String _resolveStreamUrl(String url) =>
      url.replaceFirst('host.docker.internal', '127.0.0.1');

  /// Per-track query so identical `stream_url` rows still get distinct [UrlSource]s
  /// (avoids the native player sticking to one decoded stream).
  String _playbackUrlForItem(MusicTaskHistoryItem item) {
    final raw = _resolveStreamUrl(item.streamUrl!);
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.hasScheme) return raw;
    final qp = Map<String, String>.from(uri.queryParameters);
    qp['afwa_track'] = item.id;
    return uri.replace(queryParameters: qp).toString();
  }

  Future<void> _playStream(String url) async {
    try {
      _activeStreamUrl = url;
      await _player.stop();
      await _player.release();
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
    setState(() {
      _currentIndex = safe;
    });
    final playback = _items.isNotEmpty && safe < _items.length
        ? _playbackUrlForItem(_items[safe])
        : _resolveStreamUrl(_playlist[safe]);
    // Same URL string as now: still re-issue play (audioplayers may keep one stream).
    if (playback == _activeStreamUrl) {
      unawaited(_replayCurrent(playback));
    } else {
      unawaited(_playStream(playback));
    }
  }

  Future<void> _replayCurrent(String resolved) async {
    try {
      await _player.stop();
      await _player.release();
      await _player.play(UrlSource(resolved));
      if (!mounted) return;
      setState(() => playing = true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to play: ${error.toString()}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.state.currentPoolName ?? widget.item.title;
    final trackLabel = _items.isEmpty
        ? ''
        : '${_currentIndex + 1} / ${_items.length}';
    final prompt = _items.isEmpty
        ? ''
        : (_items[_currentIndex.clamp(0, _items.length - 1)].prompt);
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
                        unawaited(_playStream(_activeStreamUrl!));
                      }
                    } else if (_playlist.isNotEmpty) {
                      _playIndex(_currentIndex);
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
