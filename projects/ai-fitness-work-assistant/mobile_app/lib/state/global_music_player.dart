import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import '../models/history_item.dart';

/// Single app-wide audio output so the floating bar and [PlayerScreen] stay in sync
/// and music continues after popping the full-screen player.
class GlobalMusicPlayer {
  GlobalMusicPlayer._({required this.onNotify, required this.resolveStreamUrl});

  static GlobalMusicPlayer? _shared;

  /// Rewrites stream URLs when the API points at Docker's host alias.
  static String rewriteDockerHost(String url) =>
      url.replaceFirst('host.docker.internal', '127.0.0.1');

  /// Returns the app-wide player, creating it on first use. The first
  /// [onNotify] and [resolveStreamUrl] win; use the same [ChangeNotifier] for
  /// later calls so widgets rebuild correctly.
  static GlobalMusicPlayer acquire({
    required void Function() onNotify,
    required String Function(String url) resolveStreamUrl,
  }) {
    final s = _shared;
    if (s != null) return s;
    _shared = GlobalMusicPlayer._(
      onNotify: onNotify,
      resolveStreamUrl: resolveStreamUrl,
    );
    return _shared!;
  }

  static GlobalMusicPlayer? get maybeInstance => _shared;

  static Future<void> disposeShared() async {
    final g = _shared;
    _shared = null;
    if (g != null) {
      await g.stopAndClear();
      await g.dispose();
    }
  }

  final void Function() onNotify;
  final String Function(String url) resolveStreamUrl;

  AudioPlayer? _player;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<Duration>? _positionSub;

  List<MusicTaskHistoryItem> queue = [];
  int currentIndex = 0;
  bool playing = false;
  String? activeUrl;

  MusicTaskHistoryItem? get currentItem {
    if (queue.isEmpty) return null;
    final i = currentIndex.clamp(0, queue.length - 1);
    return queue[i];
  }

  Future<void> _ensurePlayer() async {
    if (_player != null) return;
    _player = AudioPlayer();
    _stateSub = _player!.onPlayerStateChanged.listen((state) {
      playing = state == PlayerState.playing;
      onNotify();
    });

    // Auto-play next track when current finishes
    Duration? duration;
    _durationSub = _player!.onDurationChanged.listen((d) {
      duration = d;
    });

    _positionSub = _player!.onPositionChanged.listen((position) {
      if (duration != null &&
          position.inMilliseconds > 0 &&
          duration!.inMilliseconds > 0 &&
          position.inMilliseconds >= duration!.inMilliseconds - 500) {
        // Track is nearly finished, skip to next
        unawaited(skipNext());
      }
    });
  }

  String playbackUrlForItem(MusicTaskHistoryItem item) {
    final raw = resolveStreamUrl(item.streamUrl!);
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.hasScheme) return raw;
    final qp = Map<String, String>.from(uri.queryParameters);
    qp['afwa_track'] = item.id;
    return uri.replace(queryParameters: qp).toString();
  }

  Future<void> playItemAt(int index) async {
    if (queue.isEmpty) return;
    final n = queue.length;
    final safe = (index % n + n) % n;
    currentIndex = safe;
    final item = queue[safe];
    final url = playbackUrlForItem(item);
    activeUrl = url;
    await _ensurePlayer();
    try {
      await _player!.stop();
      await _player!.release();
      await _player!.play(UrlSource(url));
      onNotify();
    } catch (_) {
      onNotify();
      rethrow;
    }
  }

  /// Replaces the queue and optionally starts playback at [startIndex].
  /// If [preservePlayback] is true and the queue is already playing, maintains current playback.
  Future<void> setQueue(
    List<MusicTaskHistoryItem> items, {
    int startIndex = 0,
    bool autoplay = true,
    bool preservePlayback = false,
  }) async {
    final withUrl = items
        .where((e) => e.streamUrl != null && e.streamUrl!.isNotEmpty)
        .toList();

    // If preserving playback and currently playing, just update queue without restarting
    if (preservePlayback && playing && queue.isNotEmpty && withUrl.isNotEmpty) {
      queue = withUrl;
      onNotify();
      return;
    }

    queue = withUrl;
    if (queue.isEmpty) {
      currentIndex = 0;
      activeUrl = null;
      await _player?.stop();
      playing = false;
      onNotify();
      return;
    }
    currentIndex = startIndex.clamp(0, queue.length - 1);
    if (autoplay) {
      await playItemAt(currentIndex);
    } else {
      onNotify();
    }
  }

  Future<void> pause() async {
    await _player?.pause();
  }

  Future<void> resume() async {
    if (_player != null && activeUrl != null) {
      await _player!.resume();
    }
  }

  Future<void> togglePlayPause() async {
    if (queue.isEmpty && activeUrl == null) return;
    if (playing) {
      await pause();
    } else {
      if (activeUrl != null) {
        await resume();
      } else if (queue.isNotEmpty) {
        await playItemAt(currentIndex);
      }
    }
  }

  Future<void> skipNext() => playItemAt(currentIndex + 1);

  Future<void> skipPrevious() => playItemAt(currentIndex - 1);

  Future<void> stopAndClear() async {
    queue = [];
    currentIndex = 0;
    activeUrl = null;
    playing = false;
    await _player?.stop();
    onNotify();
  }

  Future<void> dispose() async {
    await _stateSub?.cancel();
    await _durationSub?.cancel();
    await _positionSub?.cancel();
    _stateSub = null;
    _durationSub = null;
    _positionSub = null;
    await _player?.dispose();
    _player = null;
  }
}
