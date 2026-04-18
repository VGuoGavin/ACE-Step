import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/auth_session.dart';
import '../models/history_item.dart';
import '../services/api_client.dart';
import 'global_music_player.dart';
import 'pool_session_filters.dart';

class RunningSessionPoint {
  final double lat;
  final double lon;
  final DateTime at;
  const RunningSessionPoint({
    required this.lat,
    required this.lon,
    required this.at,
  });
}

class RunningSessionData {
  final String scenarioTitle;
  bool isRunning;
  Duration elapsed;
  double distanceKm;
  double speedKmh;
  final List<RunningSessionPoint> track;
  DateTime? lastPointAt;

  RunningSessionData({
    required this.scenarioTitle,
    this.isRunning = true,
    this.elapsed = Duration.zero,
    this.distanceKm = 0.0,
    this.speedKmh = 0.0,
    List<RunningSessionPoint>? track,
    this.lastPointAt,
  }) : track = track ?? <RunningSessionPoint>[];
}

class RunningSessionSummary {
  final String scenarioTitle;
  final Duration elapsed;
  final double distanceKm;
  final double avgSpeedKmh;
  final List<RunningSessionPoint> track;

  const RunningSessionSummary({
    required this.scenarioTitle,
    required this.elapsed,
    required this.distanceKm,
    required this.avgSpeedKmh,
    required this.track,
  });
}

class ScenarioSessionState {
  bool musicPrepared;
  bool finished;
  Duration elapsed;

  ScenarioSessionState({
    this.musicPrepared = false,
    this.finished = false,
    this.elapsed = Duration.zero,
  });
}

class MusicContextSnapshot {
  final List<MusicTaskHistoryItem> history;
  final String? lastStreamUrl;
  final String? resumeStreamUrl;
  final String? poolName;
  final String requestStatus;

  const MusicContextSnapshot({
    required this.history,
    required this.lastStreamUrl,
    required this.resumeStreamUrl,
    required this.poolName,
    required this.requestStatus,
  });
}

class AppState extends ChangeNotifier {
  static const int _maxTrackPoints = 2000;
  final ApiClient _api = ApiClient();
  Timer? _globalSessionTicker;
  DateTime? _lastTickAt;

  AuthSession? session;
  String? currentActivityId;
  String? activeSessionScenario;
  RunningSessionData? runningSession;
  final Map<String, ScenarioSessionState> scenarioSessions = {};
  String status = 'Ready';
  static const int playlistTargetSize = 20;

  List<ActivityHistoryItem> activityHistory = const [];
  List<MusicTaskHistoryItem> musicHistory = const [];
  bool musicRequestInProgress = false;
  bool refillInProgress = false;
  int? lastMatchedPoolCount;
  String musicRequestStatus = 'Ready to request music';
  String? lastMusicStreamUrl;
  String? currentPoolName;
  String? _activeMusicContextKey;
  final Map<String, MusicContextSnapshot> _musicContextSnapshots =
      <String, MusicContextSnapshot>{};
  String? profileImagePath;

  GlobalMusicPlayer get globalMusic {
    return GlobalMusicPlayer.acquire(
      onNotify: notifyListeners,
      resolveStreamUrl: GlobalMusicPlayer.rewriteDockerHost,
    );
  }

  VoidCallback get onMusicPlayerNotify => notifyListeners;

  bool get hasActiveSession => currentActivityId != null;
  bool get hasRunningSession => runningSession != null && hasActiveSession;

  ScenarioSessionState sessionStateFor(String scenarioTitle) {
    return scenarioSessions.putIfAbsent(
      scenarioTitle,
      () => ScenarioSessionState(),
    );
  }

  bool canStartScenario(String scenarioTitle) {
    if (!hasActiveSession) return true;
    return (activeSessionScenario ?? '') == scenarioTitle;
  }

  void markMusicPrepared(String scenarioTitle) {
    final s = sessionStateFor(scenarioTitle);
    s.musicPrepared = true;
    s.finished = false;
    notifyListeners();
  }

  void markScenarioFinished(String scenarioTitle) {
    final s = sessionStateFor(scenarioTitle);
    s.finished = true;
    notifyListeners();
  }

  void resetScenarioSession(String scenarioTitle) {
    scenarioSessions[scenarioTitle] = ScenarioSessionState();
    notifyListeners();
  }

  Future<void> register(
    String email,
    String password, {
    String? displayName,
  }) async {
    session = await _api.register(email, password, displayName: displayName);
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    session = await _api.login(email, password);
    notifyListeners();
  }

  void logout() {
    _stopGlobalSessionTicker();
    session = null;
    currentActivityId = null;
    activeSessionScenario = null;
    runningSession = null;
    scenarioSessions.clear();
    status = 'Signed out';
    activityHistory = const [];
    musicHistory = const [];
    musicRequestInProgress = false;
    refillInProgress = false;
    lastMatchedPoolCount = null;
    _activeMusicContextKey = null;
    _musicContextSnapshots.clear();
    profileImagePath = null;
    notifyListeners();
  }

  void setProfileImagePath(String? path) {
    profileImagePath = path;
    notifyListeners();
  }

  Future<void> startActivity(String type, {String? scenarioTitle}) async {
    final current = session;
    if (current == null) return;
    final scenario = scenarioTitle ?? type;
    if (hasActiveSession) {
      if ((activeSessionScenario ?? '') == scenario) {
        status = 'Already running: $scenario';
      } else {
        status = 'Finish current session before starting another one';
      }
      notifyListeners();
      return;
    }
    currentActivityId = await _api.startActivity(
      current.accessToken,
      current.userId,
      type,
    );
    activeSessionScenario = scenario;
    sessionStateFor(scenario).finished = false;
    _startGlobalSessionTicker();
    status = 'Started $type';
    notifyListeners();
  }

  Future<void> stopActivity() async {
    final current = session;
    final activityId = currentActivityId;
    if (current == null || activityId == null) return;
    status = await _api.stopActivity(
      current.accessToken,
      activityId,
      1200,
      2.5,
    );
    final finishedScenario = activeSessionScenario;
    _stopGlobalSessionTicker();
    currentActivityId = null; // Ensure UI reflects stopped state.
    activeSessionScenario = null;
    runningSession = null;
    notifyListeners();

    if (finishedScenario != null) {
      markScenarioFinished(finishedScenario);
    }
  }

  void beginRunningSession(String scenarioTitle) {
    if (runningSession == null) {
      final scenarioState = sessionStateFor(scenarioTitle);
      runningSession = RunningSessionData(
        scenarioTitle: scenarioTitle,
        elapsed: scenarioState.elapsed,
      );
      notifyListeners();
    }
  }

  void pauseRunningSession() {
    final s = runningSession;
    if (s == null) return;
    s.isRunning = false;
    notifyListeners();
  }

  void resumeRunningSession() {
    final s = runningSession;
    if (s == null) return;
    s.isRunning = true;
    _lastTickAt = DateTime.now();
    notifyListeners();
  }

  void tickRunningSession(Duration delta) {
    final s = runningSession;
    if (s == null || !s.isRunning) return;
    s.elapsed += delta;
    notifyListeners();
  }

  void updateRunningMetrics({
    required double speedKmh,
    required double? segmentMeters,
    required double lat,
    required double lon,
    required DateTime at,
  }) {
    final s = runningSession;
    if (s == null) return;
    if (!s.isRunning) return;
    s.speedKmh = speedKmh;
    if (segmentMeters != null && segmentMeters.isFinite && segmentMeters >= 0) {
      s.distanceKm += segmentMeters / 1000.0;
    }
    s.track.add(RunningSessionPoint(lat: lat, lon: lon, at: at));
    if (s.track.length > _maxTrackPoints) {
      s.track.removeRange(0, s.track.length - _maxTrackPoints);
    }
    s.lastPointAt = at;
    notifyListeners();
  }

  Future<RunningSessionSummary?> finishRunningSession() async {
    final s = runningSession;
    if (s == null) return null;
    final elapsed = s.elapsed;
    final dist = s.distanceKm;
    final avg = elapsed.inSeconds > 0
        ? dist / (elapsed.inSeconds / 3600.0)
        : 0.0;
    final track = List<RunningSessionPoint>.of(s.track);
    final scenarioTitle = s.scenarioTitle;
    await stopActivity();
    return RunningSessionSummary(
      scenarioTitle: scenarioTitle,
      elapsed: elapsed,
      distanceKm: dist,
      avgSpeedKmh: avg,
      track: track,
    );
  }

  void _startGlobalSessionTicker() {
    _globalSessionTicker?.cancel();
    _lastTickAt = DateTime.now();
    _globalSessionTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      _onGlobalSessionTick();
    });
  }

  void _stopGlobalSessionTicker() {
    _globalSessionTicker?.cancel();
    _globalSessionTicker = null;
    _lastTickAt = null;
  }

  void _onGlobalSessionTick() {
    final scenario = activeSessionScenario;
    if (currentActivityId == null || scenario == null) return;

    var shouldTick = true;
    final rs = runningSession;
    if (rs != null && rs.scenarioTitle == scenario) {
      shouldTick = rs.isRunning;
    }
    if (!shouldTick) return;

    final now = DateTime.now();
    final delta = _lastTickAt == null
        ? const Duration(seconds: 1)
        : now.difference(_lastTickAt!);
    _lastTickAt = now;
    if (delta <= Duration.zero) return;

    final ss = sessionStateFor(scenario);
    ss.elapsed += delta;
    if (rs != null && rs.scenarioTitle == scenario) {
      rs.elapsed = ss.elapsed;
    }
    notifyListeners();
  }

  Future<void> queueMusic() async {
    final current = session;
    if (current == null) return;
    final result = await _api.generateMusic(
      current.accessToken,
      current.userId,
      activityId: currentActivityId,
    );
    status = 'Music queued: ${result.taskId}';
    notifyListeners();
  }

  static String musicContextKey({required String mode, required String mood}) {
    return '${mode.trim().toLowerCase()}|${mood.trim().toLowerCase()}';
  }

  static bool shouldResetHistoryForMusicContext({
    required String? previousContextKey,
    required String nextContextKey,
  }) {
    if (previousContextKey == null || previousContextKey.isEmpty) return false;
    return previousContextKey != nextContextKey;
  }

  @visibleForTesting
  String? get activeMusicContextKey => _activeMusicContextKey;

  @visibleForTesting
  int get cachedMusicContextCount => _musicContextSnapshots.length;

  Future<void> activateMusicContext({
    required String mode,
    required String mood,
  }) async {
    if (musicRequestInProgress) return;
    final nextContextKey = musicContextKey(mode: mode, mood: mood);
    if (_activeMusicContextKey == nextContextKey) return;

    _cacheActiveMusicContextSnapshot();
    _activeMusicContextKey = nextContextKey;

    final snapshot = _musicContextSnapshots[nextContextKey];
    if (snapshot == null) {
      musicHistory = const [];
      lastMusicStreamUrl = null;
      currentPoolName = null;
      musicRequestStatus = 'Ready to request music';
      await globalMusic.stopAndClear();
      notifyListeners();
      return;
    }

    musicHistory = List<MusicTaskHistoryItem>.of(snapshot.history);
    currentPoolName = snapshot.poolName;
    musicRequestStatus = snapshot.requestStatus;
    lastMusicStreamUrl =
        (snapshot.resumeStreamUrl != null && snapshot.resumeStreamUrl!.isNotEmpty)
        ? snapshot.resumeStreamUrl
        : snapshot.lastStreamUrl;

    await _syncGlobalQueueFromHistory(preservePlayback: false);
    notifyListeners();
  }

  void _cacheActiveMusicContextSnapshot() {
    final key = _activeMusicContextKey;
    if (key == null || key.isEmpty) return;

    final hasState =
        musicHistory.isNotEmpty ||
        ((lastMusicStreamUrl ?? '').isNotEmpty) ||
        ((currentPoolName ?? '').isNotEmpty);
    if (!hasState) return;

    final resumeStreamUrl =
        globalMusic.currentItem?.streamUrl?.trim().isNotEmpty == true
        ? globalMusic.currentItem!.streamUrl
        : lastMusicStreamUrl;

    _musicContextSnapshots[key] = MusicContextSnapshot(
      history: List<MusicTaskHistoryItem>.of(musicHistory),
      lastStreamUrl: lastMusicStreamUrl,
      resumeStreamUrl: resumeStreamUrl,
      poolName: currentPoolName,
      requestStatus: musicRequestStatus,
    );
  }

  Future<void> requestMusic({
    required String prompt,
    String mode = 'working',
    String mood = 'focused',
    bool instrumental = true,
    int bpm = 120,
    int durationSeconds = 120,
  }) async {
    final current = session;
    if (current == null) return;
    final nextContextKey = musicContextKey(mode: mode, mood: mood);

    if (musicRequestInProgress) {
      musicRequestStatus = 'A music request is already in progress';
      notifyListeners();
      return;
    }

    if (_activeMusicContextKey != nextContextKey) {
      await activateMusicContext(mode: mode, mood: mood);
    }

    musicRequestInProgress = true;
    refillInProgress = false;
    lastMatchedPoolCount = null;
    musicRequestStatus = 'Submitting request...';
    lastMusicStreamUrl = null;
    notifyListeners();
    try {
      currentPoolName = null;
      final result = await _api.generateMusic(
        current.accessToken,
        current.userId,
        mode: mode,
        mood: mood,
        instrumental: instrumental,
        bpm: bpm,
        durationSeconds: durationSeconds,
        description: prompt,
        activityId: currentActivityId,
      );

      final fallbackEntries = result.fromPool
          ? (result.poolEntries.isNotEmpty
                ? result.poolEntries
                : (result.poolStreamUrl != null
                      ? [
                          MusicPoolEntryResult(
                            streamUrl: result.poolStreamUrl!,
                            prompt: result.prompt,
                            name: result.poolName,
                            scenario: mode,
                            mood: mood,
                            bpm: bpm,
                            durationSeconds: durationSeconds,
                          ),
                        ]
                      : []))
          : const <MusicPoolEntryResult>[];

      if (result.poolEntries.isNotEmpty) {
        lastMatchedPoolCount = result.poolEntries.length;
      }

      if (fallbackEntries.isNotEmpty) {
        final now = DateTime.now();
        final historyEntries = fallbackEntries.map((entry) {
          final label = (entry.name != null && entry.name!.isNotEmpty)
              ? '${entry.name} · ${entry.prompt}'
              : entry.prompt;
          return MusicTaskHistoryItem(
            id: '${result.taskId}-${entry.streamUrl.hashCode}',
            provider: 'pool',
            prompt: label,
            status: 'pooled',
            streamUrl: entry.streamUrl,
            errorMessage: null,
            createdAt: now,
            completedAt: now,
          );
        }).toList();

        musicHistory = _mergeMusicHistoryByStreamOrId(
          primary: historyEntries,
          secondary: musicHistory,
        );

        final currentEntry = fallbackEntries.first;
        lastMusicStreamUrl = currentEntry.streamUrl;
        currentPoolName = currentEntry.name ?? result.poolName;
        if (result.status == 'completed') {
          refillInProgress = false;
          musicRequestStatus =
              'Playing cached mix: ${currentPoolName ?? 'pool track'}';
        } else {
          refillInProgress = true;
          final reuseLabel = result.reusedTask ? ' (reused task)' : '';
          musicRequestStatus =
              'Playing cached mix, refilling playlist$reuseLabel...';
        }
        unawaited(_syncGlobalQueueFromHistory(preservePlayback: false));
        notifyListeners();
      }

      if (result.status == 'completed') {
        refillInProgress = false;
        await _refreshActivityHistoryOnly();
        notifyListeners();
        return;
      }

      refillInProgress = true;
      final taskId = result.taskId;
      final reuseLabel = result.reusedTask ? ' (reused)' : '';
      musicRequestStatus = 'Queued refill task $taskId$reuseLabel';
      notifyListeners();

      final deadline = DateTime.now().add(const Duration(minutes: 12));
      while (DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(seconds: 3));
        final statusResult = await _api.musicTaskStatus(
          current.accessToken,
          taskId,
        );
        final task = statusResult.task;
        musicRequestStatus = 'Status: ${task.status}';
        refillInProgress =
            task.status == 'queued' || task.status == 'processing';

        var playlistHistory = _playlistEntriesToHistory(
          taskId: task.id,
          playlistEntries: statusResult.playlistEntries,
          fallbackPrompt: task.prompt,
        );
        playlistHistory = _retainOnlyGeneratedRefillEntries(
          task: task,
          playlistHistory: playlistHistory,
        );
        musicHistory = _mergeMusicHistoryByStreamOrId(
          primary: [task, ...playlistHistory],
          secondary: musicHistory,
        );

        if (playlistHistory.isNotEmpty) {
          final newest = playlistHistory.firstWhere(
            (entry) => entry.streamUrl != null && entry.streamUrl!.isNotEmpty,
            orElse: () => playlistHistory.first,
          );
          if (newest.streamUrl != null && newest.streamUrl!.isNotEmpty) {
            lastMusicStreamUrl = newest.streamUrl;
          }
        }

        unawaited(_syncGlobalQueueFromHistory(preservePlayback: true));
        notifyListeners();

        if (task.status == 'completed') {
          refillInProgress = false;
          lastMusicStreamUrl = task.streamUrl ?? lastMusicStreamUrl;
          musicRequestStatus = 'Completed';
          await _refreshActivityHistoryOnly();
          notifyListeners();
          return;
        }
        if (task.status == 'failed') {
          refillInProgress = false;
          final hasFallbackPlayback =
              playlistHistory.any(
                (entry) =>
                    entry.streamUrl != null && entry.streamUrl!.isNotEmpty,
              ) ||
              musicHistory.any(
                (entry) =>
                    entry.streamUrl != null && entry.streamUrl!.isNotEmpty,
              );
          final failureReason = task.errorMessage ?? 'unknown';
          musicRequestStatus = hasFallbackPlayback
              ? 'Refill failed, staying on cached pool mix: $failureReason'
              : 'Error: refill failed: $failureReason';
          await _refreshActivityHistoryOnly();
          notifyListeners();
          return;
        }
        if (task.status == 'cancelled') {
          refillInProgress = false;
          musicRequestStatus =
              'Cancelled: ${task.errorMessage ?? 'activity ended'}';
          await _refreshActivityHistoryOnly();
          notifyListeners();
          return;
        }
      }

      musicRequestStatus =
          'Refill still running in background. Pull to refresh for latest tracks.';
      await _refreshActivityHistoryOnly();
      notifyListeners();
    } catch (error) {
      final hasFallbackPlayback =
          (lastMusicStreamUrl != null && lastMusicStreamUrl!.isNotEmpty) ||
          musicHistory.any(
            (entry) => entry.streamUrl != null && entry.streamUrl!.isNotEmpty,
          );
      musicRequestStatus = hasFallbackPlayback
          ? 'Refill request error, staying on cached pool mix: ${error.toString()}'
          : 'Error: ${error.toString()}';
    } finally {
      musicRequestInProgress = false;
      notifyListeners();
    }
  }

  Future<void> _refreshActivityHistoryOnly() async {
    final current = session;
    if (current == null) return;
    activityHistory = await _api.activitiesHistory(current.accessToken);
  }

  Future<void> refreshHistory({bool mergeMusicHistory = false}) async {
    final current = session;
    if (current == null) return;
    await _refreshActivityHistoryOnly();
    final fetchedMusicHistory = await _api.musicHistory(current.accessToken);
    musicHistory = mergeMusicHistory
        ? _mergeMusicHistoryByStreamOrId(
            primary: musicHistory,
            secondary: fetchedMusicHistory,
          )
        : fetchedMusicHistory;
    refillInProgress = musicHistory.any(
      (item) => item.status == 'queued' || item.status == 'processing',
    );
    unawaited(_syncGlobalQueueFromHistory());
    notifyListeners();
  }

  Future<void> _syncGlobalQueueFromHistory({
    bool preservePlayback = true,
  }) async {
    final queue = musicHistory
        .where((item) => item.streamUrl != null && item.streamUrl!.isNotEmpty)
        .toList();
    if (queue.isEmpty) {
      await globalMusic.stopAndClear();
      _cacheActiveMusicContextSnapshot();
      return;
    }
    final target = lastMusicStreamUrl != null
        ? queue.indexWhere((item) {
            final resolvedItem = GlobalMusicPlayer.rewriteDockerHost(
              item.streamUrl!,
            );
            final resolvedLast = GlobalMusicPlayer.rewriteDockerHost(
              lastMusicStreamUrl!,
            );
            return resolvedItem == resolvedLast;
          })
        : -1;
    final startIndex = target >= 0 ? target : 0;
    await globalMusic.setQueue(
      queue,
      startIndex: startIndex,
      preservePlayback: preservePlayback,
    );
    _cacheActiveMusicContextSnapshot();
  }

  Future<void> playDefaultPoolMusic({
    ({String? scenario, String? mood})? filters,
  }) async {
    final current = session;
    if (current == null) return;
    final useFilters = filters ?? activeSessionPoolFilters();
    final list = await fetchMusicPoolTracks(
      scenario: useFilters?.scenario,
      mood: useFilters?.mood,
      limit: 24,
      minDesired: 12,
    );
    if (list.isEmpty) return;
    final withUrl = list
        .where((item) => item.streamUrl != null && item.streamUrl!.isNotEmpty)
        .toList();
    if (withUrl.isEmpty) return;
    musicHistory = withUrl;
    lastMusicStreamUrl = withUrl.first.streamUrl;
    final name = withUrl.first.prompt;
    currentPoolName = name.isNotEmpty ? name : null;
    musicRequestStatus = 'Playing default mix';
    notifyListeners();
    unawaited(_syncGlobalQueueFromHistory());
  }

  /// Maps [activeSessionScenario] to pool filters (see [poolFiltersForActiveScenario]).
  ({String scenario, String mood})? activeSessionPoolFilters() =>
      poolFiltersForActiveScenario(activeSessionScenario);

  List<MusicTaskHistoryItem> _mergeMusicHistoryByStreamOrId({
    required Iterable<MusicTaskHistoryItem> primary,
    required Iterable<MusicTaskHistoryItem> secondary,
  }) {
    final merged = <MusicTaskHistoryItem>[];
    final seen = <String>{};

    void addHistory(MusicTaskHistoryItem item) {
      final key = item.streamUrl ?? item.id;
      if (seen.add(key)) merged.add(item);
    }

    for (final item in primary) {
      addHistory(item);
    }
    for (final item in secondary) {
      addHistory(item);
    }
    return merged;
  }

  @visibleForTesting
  static List<MusicTaskHistoryItem> retainOnlyGeneratedRefillEntries({
    required MusicTaskHistoryItem task,
    required List<MusicTaskHistoryItem> playlistHistory,
  }) {
    final stream = task.streamUrl?.trim() ?? '';
    if (stream.isEmpty) return const [];
    return playlistHistory.where((entry) => entry.streamUrl == stream).toList();
  }

  List<MusicTaskHistoryItem> _retainOnlyGeneratedRefillEntries({
    required MusicTaskHistoryItem task,
    required List<MusicTaskHistoryItem> playlistHistory,
  }) {
    return retainOnlyGeneratedRefillEntries(
      task: task,
      playlistHistory: playlistHistory,
    );
  }

  List<MusicTaskHistoryItem> _playlistEntriesToHistory({
    required String taskId,
    required List<MusicPoolEntryResult> playlistEntries,
    required String fallbackPrompt,
  }) {
    final now = DateTime.now();
    return playlistEntries.asMap().entries.map((entry) {
      final index = entry.key;
      final value = entry.value;
      final label = (value.name != null && value.name!.isNotEmpty)
          ? '${value.name} · ${value.prompt}'
          : (value.prompt.isNotEmpty ? value.prompt : fallbackPrompt);
      return MusicTaskHistoryItem(
        id: '$taskId-playlist-$index-${value.streamUrl.hashCode}',
        status: 'pooled',
        provider: 'pool',
        prompt: label,
        streamUrl: value.streamUrl,
        errorMessage: null,
        createdAt: now,
        completedAt: now,
      );
    }).toList();
  }

  /// Browse server music pool. Merges broader queries when strict filters return
  /// fewer than [minDesired] tracks (exact scenario+mood often only matches a handful in DB).
  Future<List<MusicTaskHistoryItem>> fetchMusicPoolTracks({
    String? scenario,
    String? mood,
    int limit = 80,
    int minDesired = 12,
  }) async {
    final current = session;
    if (current == null) return const [];

    Future<List<MusicTaskHistoryItem>> pool({String? s, String? m}) =>
        _api.musicPoolEntries(
          current.accessToken,
          scenario: s,
          mood: m,
          limit: limit,
        );

    final ordered = <MusicTaskHistoryItem>[];
    final seen = <String>{};

    void appendDistinct(Iterable<MusicTaskHistoryItem> rows) {
      for (final e in rows) {
        if (seen.add(e.id)) ordered.add(e);
      }
    }

    appendDistinct(await pool(s: scenario, m: mood));

    if (ordered.length >= minDesired ||
        ((scenario == null || scenario.isEmpty) &&
            (mood == null || mood.isEmpty))) {
      return ordered.take(limit).toList();
    }

    if (scenario != null &&
        scenario.isNotEmpty &&
        mood != null &&
        mood.isNotEmpty) {
      appendDistinct(await pool(s: scenario, m: null));
      if (ordered.length < minDesired) {
        appendDistinct(await pool(s: null, m: mood));
      }
    }

    if (ordered.length < minDesired) {
      appendDistinct(await pool(s: null, m: null));
    }

    return ordered.take(limit).toList();
  }
}
