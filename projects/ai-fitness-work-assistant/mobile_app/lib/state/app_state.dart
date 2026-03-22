import 'package:flutter/material.dart';

import '../models/auth_session.dart';
import '../models/history_item.dart';
import '../services/api_client.dart';

class AppState extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  AuthSession? session;
  String? currentActivityId;
  String status = 'Ready';
  List<ActivityHistoryItem> activityHistory = const [];
  List<MusicTaskHistoryItem> musicHistory = const [];
  bool musicRequestInProgress = false;
  String musicRequestStatus = 'Ready to request music';
  String? lastMusicStreamUrl;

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
    session = null;
    currentActivityId = null;
    status = 'Signed out';
    activityHistory = const [];
    musicHistory = const [];
    notifyListeners();
  }

  Future<void> startActivity(String type) async {
    final current = session;
    if (current == null) return;
    currentActivityId = await _api.startActivity(
      current.accessToken,
      current.userId,
      type,
    );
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
      final taskId = await _api.generateMusic(
        current.accessToken,
        current.userId,
        mode: mode,
        mood: mood,
        instrumental: instrumental,
        bpm: bpm,
        durationSeconds: durationSeconds,
        description: prompt,
      );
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
