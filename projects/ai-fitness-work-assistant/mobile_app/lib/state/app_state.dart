import 'dart:async';

import 'package:flutter/material.dart';

import '../models/auth_session.dart';
import '../models/history_item.dart';
import '../services/api_client.dart';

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

class AppState extends ChangeNotifier {
  final ApiClient _api = ApiClient();
  Timer? _globalSessionTicker;
  DateTime? _lastTickAt;

  AuthSession? session;
  String? currentActivityId;
  String? activeSessionScenario;
  RunningSessionData? runningSession;
  final Map<String, ScenarioSessionState> scenarioSessions = {};
  String status = 'Ready';
  List<ActivityHistoryItem> activityHistory = const [];
  List<MusicTaskHistoryItem> musicHistory = const [];
  bool musicRequestInProgress = false;
  String musicRequestStatus = 'Ready to request music';
  String? lastMusicStreamUrl;
  String? currentPoolName;
  String? profileImagePath;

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
    if (!canStartScenario(scenario)) return;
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
    if (s.track.length > 2000) {
      s.track.removeRange(0, s.track.length - 2000);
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
    final taskId = await _api.generateMusic(
      current.accessToken,
      current.userId,
    );
    status = 'Music queued: $taskId';
    notifyListeners();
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
    musicRequestInProgress = true;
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
      );

      if (result.fromPool && result.poolStreamUrl != null) {
        lastMusicStreamUrl = result.poolStreamUrl;
        currentPoolName = result.poolName;
        musicRequestStatus =
            'Playing cached mix: ${result.poolName ?? 'pool track'}';
        musicRequestInProgress = false;
        musicHistory = [
          MusicTaskHistoryItem(
            id: result.taskId,
            provider: result.provider,
            prompt: result.prompt,
            status: 'pooled',
            streamUrl: result.poolStreamUrl,
            errorMessage: null,
            createdAt: DateTime.now(),
            completedAt: DateTime.now(),
          ),
          ...musicHistory,
        ];
        notifyListeners();
        return;
      }

      final taskId = result.taskId;
      musicRequestStatus = 'Queued task $taskId';
      notifyListeners();

      final deadline = DateTime.now().add(const Duration(minutes: 6));
      while (DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(seconds: 3));
        final task = await _api.musicTaskStatus(current.accessToken, taskId);
        musicRequestStatus = 'Status: ${task.status}';
        musicHistory = [
          task,
          ...musicHistory.where((item) => item.id != task.id),
        ];
        notifyListeners();

        if (task.status == 'completed') {
          lastMusicStreamUrl = task.streamUrl;
          musicRequestStatus = 'Completed';
          await refreshHistory();
          return;
        }
        if (task.status == 'failed') {
          musicRequestStatus = 'Failed: ${task.errorMessage ?? 'unknown'}';
          await refreshHistory();
          return;
        }
      }

      musicRequestStatus = 'Timed out waiting for ACE-Step';
    } catch (error) {
      musicRequestStatus = 'Error: ${error.toString()}';
    } finally {
      musicRequestInProgress = false;
      notifyListeners();
    }
  }

  Future<void> refreshHistory() async {
    final current = session;
    if (current == null) return;
    activityHistory = await _api.activitiesHistory(current.accessToken);
    musicHistory = await _api.musicHistory(current.accessToken);
    notifyListeners();
  }
}
