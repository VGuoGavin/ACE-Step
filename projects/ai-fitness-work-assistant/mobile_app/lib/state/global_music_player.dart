import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../models/history_item.dart';
import '../services/api_client.dart';

/// Single app-wide audio output so the floating bar and [PlayerScreen] stay in sync
/// and music continues after popping the full-screen player.
class GlobalMusicPlayer {
  GlobalMusicPlayer._({required this.onNotify, required this.resolveStreamUrl});

  static GlobalMusicPlayer? _shared;

  /// Rewrites stream URLs so localhost/docker URLs returned by backend are
  /// reachable from the current app runtime (simulator/device).
  static String rewriteDockerHost(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return url;
    final apiUri = Uri.tryParse(ApiClient.baseUrl);
    if (apiUri == null || !apiUri.hasScheme || apiUri.host.isEmpty) {
      return url.replaceFirst('host.docker.internal', '127.0.0.1');
    }
    final localHosts = {'127.0.0.1', 'localhost', 'host.docker.internal'};
    if (!localHosts.contains(uri.host)) return url;
    return uri
        .replace(
          scheme: apiUri.scheme,
          host: apiUri.host,
          port: apiUri.hasPort ? apiUri.port : null,
        )
        .toString();
  }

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

  static const Duration overlapWindow = Duration(seconds: 8);
  static const Duration _fadeStep = Duration(milliseconds: 100);

  AudioPlayer? _activePlayer;
  AudioPlayer? _standbyPlayer;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _durationSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<void>? _completeSub;
  Duration? _activeDuration;
  int _playbackGeneration = 0;
  bool _crossfadeInProgress = false;
  bool _durationProbeInFlight = false;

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
    if (_activePlayer != null && _standbyPlayer != null) return;
    _activePlayer ??= AudioPlayer();
    _standbyPlayer ??= AudioPlayer();
    await _attachActivePlayerListeners();
  }

  Future<void> _attachActivePlayerListeners() async {
    await _stateSub?.cancel();
    await _durationSub?.cancel();
    await _positionSub?.cancel();
    await _completeSub?.cancel();

    final player = _activePlayer;
    if (player == null) return;

    _stateSub = player.onPlayerStateChanged.listen((state) {
      playing = state == PlayerState.playing || _crossfadeInProgress;
      onNotify();
    });

    _durationSub = player.onDurationChanged.listen((d) {
      _activeDuration = d;
    });

    _positionSub = player.onPositionChanged.listen((position) {
      if (_activeDuration == null && !_durationProbeInFlight) {
        _durationProbeInFlight = true;
        unawaited(() async {
          try {
            _activeDuration = await player.getDuration();
          } finally {
            _durationProbeInFlight = false;
          }
        }());
      }
      if (_crossfadeInProgress || queue.length < 2) return;
      if (!shouldStartOverlapTransition(
        duration: _activeDuration,
        position: position,
        overlap: overlapWindow,
      )) {
        return;
      }
      unawaited(_startOverlapTransition());
    });

    _completeSub = player.onPlayerComplete.listen((_) {
      if (_crossfadeInProgress || queue.length < 2) return;
      unawaited(skipNext());
    });
  }

  @visibleForTesting
  static bool shouldStartOverlapTransition({
    required Duration? duration,
    required Duration position,
    required Duration overlap,
  }) {
    if (duration == null || overlap <= Duration.zero) return false;
    if (duration <= overlap) return false;
    final remaining = duration - position;
    return remaining > Duration.zero && remaining <= overlap;
  }

  String playbackUrlForItem(MusicTaskHistoryItem item) {
    final raw = resolveStreamUrl(item.streamUrl!);
    final uri = Uri.tryParse(raw);
    if (uri == null || !uri.hasScheme) return raw;
    final qp = Map<String, String>.from(uri.queryParameters);
    qp['afwa_track'] = item.id;
    return uri.replace(queryParameters: qp).toString();
  }

  String? _extractLocalAudioPath(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    if (!uri.path.endsWith('/v1/audio')) return null;
    final localPath = uri.queryParameters['path'];
    if (localPath == null || !localPath.startsWith('/')) return null;
    return localPath;
  }

  bool _isGeneratedMusicPath(String localPath) {
    return localPath.contains('/generated_music/');
  }

  bool _isAceStepCachePath(String localPath) {
    return localPath.contains('/.cache/acestep/tmp/api_audio/');
  }

  bool _shouldUseLocalProxyPath(String localPath) {
    return _isGeneratedMusicPath(localPath) || _isAceStepCachePath(localPath);
  }

  String _rewriteToLocalAudioProxy(String url) {
    final normalized = rewriteDockerHost(url);
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasScheme) return normalized;
    final localPath = _extractLocalAudioPath(normalized);
    if (localPath == null) return normalized;
    if (!_shouldUseLocalProxyPath(localPath)) return normalized;
    final apiUri = Uri.tryParse(ApiClient.baseUrl);
    if (apiUri == null || !apiUri.hasScheme || apiUri.host.isEmpty) {
      return normalized;
    }
    return uri
        .replace(
          scheme: apiUri.scheme,
          host: apiUri.host,
          port: apiUri.hasPort ? apiUri.port : null,
          path: '/music/local-audio',
          queryParameters: {'path': localPath},
        )
        .toString();
  }

  Source _sourceForUrl(String url) {
    return UrlSource(_rewriteToLocalAudioProxy(url));
  }

  @visibleForTesting
  static (double fromVolume, double toVolume) computeCrossfadeVolumes(
    double progress,
  ) {
    final p = progress.clamp(0.0, 1.0);
    final from = math.cos(p * math.pi / 2);
    final to = math.sin(p * math.pi / 2);
    return (from, to);
  }

  Future<void> _startOverlapTransition() async {
    if (_crossfadeInProgress || queue.length < 2) return;
    final active = _activePlayer;
    final standby = _standbyPlayer;
    if (active == null || standby == null) return;

    final generation = _playbackGeneration;
    final nextIndex = (currentIndex + 1) % queue.length;
    final nextItem = queue[nextIndex];
    final nextUrl = playbackUrlForItem(nextItem);

    _crossfadeInProgress = true;
    onNotify();

    try {
      await standby.stop();
      await standby.release();
      await standby.setVolume(0.0);
      await standby.play(_sourceForUrl(nextUrl));
      await standby.setVolume(0.0);

      final stepCount = (overlapWindow.inMilliseconds ~/ _fadeStep.inMilliseconds)
          .clamp(1, 200);
      for (var i = 1; i <= stepCount; i++) {
        if (generation != _playbackGeneration) return;
        final progress = i / stepCount;
        final (fromVolume, toVolume) = computeCrossfadeVolumes(progress);
        await active.setVolume(fromVolume);
        await standby.setVolume(toVolume);
        await Future.delayed(_fadeStep);
      }
      if (generation != _playbackGeneration) return;

      await active.stop();
      await active.release();

      _activePlayer = standby;
      _standbyPlayer = active;
      currentIndex = nextIndex;
      activeUrl = nextUrl;
      _activeDuration = null;
      await _attachActivePlayerListeners();
      await _activePlayer!.setVolume(1.0);
      playing = true;
      onNotify();
    } catch (_) {
      if (generation != _playbackGeneration) return;
      await playItemAt(nextIndex);
      return;
    } finally {
      if (generation == _playbackGeneration) {
        _crossfadeInProgress = false;
        onNotify();
      }
    }
  }

  Future<void> playItemAt(int index, {int attempted = 0}) async {
    if (queue.isEmpty) return;
    final n = queue.length;
    final safe = (index % n + n) % n;
    currentIndex = safe;
    final item = queue[safe];
    final url = playbackUrlForItem(item);
    activeUrl = url;
    await _ensurePlayer();
    _playbackGeneration += 1;
    _crossfadeInProgress = false;
    final active = _activePlayer;
    final standby = _standbyPlayer;
    if (active == null || standby == null) return;
    try {
      await standby.stop();
      await standby.release();
      await active.stop();
      await active.release();
      await active.setVolume(1.0);
      await active.play(_sourceForUrl(url));
      await active.setVolume(1.0);
      _activeDuration = null;
      await _attachActivePlayerListeners();
      playing = true;
      onNotify();
    } catch (_) {
      playing = false;
      onNotify();
      final canTryNext = n > 1 && attempted < (n - 1);
      if (!canTryNext) rethrow;
      await playItemAt(safe + 1, attempted: attempted + 1);
    }
  }

  /// Replaces the queue and optionally starts playback at [startIndex].
  /// If [preservePlayback] is true and the queue is already playing, maintains current playback.
  @visibleForTesting
  static bool shouldPreserveQueueOnRefill({
    required bool preservePlayback,
    required bool isPlaying,
    required String? currentActiveUrl,
    required bool hasExistingQueue,
    required bool hasIncomingQueue,
  }) {
    if (!preservePlayback || !hasExistingQueue || !hasIncomingQueue) {
      return false;
    }
    if (isPlaying) return true;
    final hasActiveUrl = (currentActiveUrl ?? '').trim().isNotEmpty;
    return hasActiveUrl;
  }

  @visibleForTesting
  static List<T> reorderForSeamlessRefill<T>({
    required List<T> existingQueue,
    required List<T> incomingQueue,
    required String? currentActiveKey,
    required String Function(T item) keyOf,
  }) {
    if (currentActiveKey == null ||
        currentActiveKey.isEmpty ||
        existingQueue.isEmpty ||
        incomingQueue.isEmpty) {
      return incomingQueue;
    }

    final existingKeys = existingQueue.map(keyOf).toSet();
    final stableItems = <T>[];
    final newcomers = <T>[];

    for (final item in incomingQueue) {
      final key = keyOf(item);
      if (existingKeys.contains(key)) {
        stableItems.add(item);
      } else {
        newcomers.add(item);
      }
    }

    if (newcomers.isEmpty) {
      return incomingQueue;
    }

    final currentIndex = stableItems.indexWhere(
      (item) => keyOf(item) == currentActiveKey,
    );
    if (currentIndex < 0) {
      return incomingQueue;
    }

    return [
      ...stableItems.take(currentIndex + 1),
      ...newcomers,
      ...stableItems.skip(currentIndex + 1),
    ];
  }

  Future<void> setQueue(
    List<MusicTaskHistoryItem> items, {
    int startIndex = 0,
    bool autoplay = true,
    bool preservePlayback = false,
  }) async {
    final withUrl = items
        .where((e) => e.streamUrl != null && e.streamUrl!.isNotEmpty)
        .toList();

    // If preserving playback and we have an active track context (playing or paused),
    // just update queue without restarting. Keep currentIndex aligned to the active URL
    // so auto-next doesn't replay the same track.
    if (shouldPreserveQueueOnRefill(
      preservePlayback: preservePlayback,
      isPlaying: playing,
      currentActiveUrl: activeUrl,
      hasExistingQueue: queue.isNotEmpty,
      hasIncomingQueue: withUrl.isNotEmpty,
    )) {
      final currentActive = activeUrl;
      final reorderedQueue = reorderForSeamlessRefill<MusicTaskHistoryItem>(
        existingQueue: queue,
        incomingQueue: withUrl,
        currentActiveKey: currentActive,
        keyOf: (item) => playbackUrlForItem(item),
      );
      queue = reorderedQueue;
      if (currentActive != null && currentActive.isNotEmpty) {
        final alignedIndex = queue.indexWhere(
          (item) => playbackUrlForItem(item) == currentActive,
        );
        if (alignedIndex >= 0) {
          currentIndex = alignedIndex;
        } else {
          currentIndex = currentIndex.clamp(0, queue.length - 1);
        }
      } else {
        currentIndex = currentIndex.clamp(0, queue.length - 1);
      }
      onNotify();
      return;
    }

    queue = withUrl;
    if (queue.isEmpty) {
      currentIndex = 0;
      activeUrl = null;
      _playbackGeneration += 1;
      _crossfadeInProgress = false;
      await _activePlayer?.stop();
      await _standbyPlayer?.stop();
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
    _playbackGeneration += 1;
    _crossfadeInProgress = false;
    await _activePlayer?.pause();
    await _standbyPlayer?.pause();
    playing = false;
    onNotify();
  }

  Future<void> resume() async {
    final active = _activePlayer;
    if (active != null && activeUrl != null) {
      await active.resume();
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
    _playbackGeneration += 1;
    _crossfadeInProgress = false;
    queue = [];
    currentIndex = 0;
    activeUrl = null;
    playing = false;
    await _activePlayer?.stop();
    await _standbyPlayer?.stop();
    onNotify();
  }

  Future<void> dispose() async {
    await _stateSub?.cancel();
    await _durationSub?.cancel();
    await _positionSub?.cancel();
    await _completeSub?.cancel();
    _stateSub = null;
    _durationSub = null;
    _positionSub = null;
    _completeSub = null;
    await _activePlayer?.dispose();
    await _standbyPlayer?.dispose();
    _activePlayer = null;
    _standbyPlayer = null;
  }
}
