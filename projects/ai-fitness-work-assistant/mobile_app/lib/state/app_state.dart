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

  Future<void> register(String email, String password, {String? displayName}) async {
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
    currentActivityId = await _api.startActivity(current.accessToken, current.userId, type);
    status = 'Started $type';
    notifyListeners();
  }

  Future<void> stopActivity() async {
    final current = session;
    final activityId = currentActivityId;
    if (current == null || activityId == null) return;
    status = await _api.stopActivity(current.accessToken, activityId, 1200, 2.5);
    notifyListeners();
  }

  Future<void> queueMusic() async {
    final current = session;
    if (current == null) return;
    final taskId = await _api.generateMusic(current.accessToken, current.userId);
    status = 'Music queued: $taskId';
    notifyListeners();
  }

  Future<void> refreshHistory() async {
    final current = session;
    if (current == null) return;
    activityHistory = await _api.activitiesHistory(current.accessToken);
    musicHistory = await _api.musicHistory(current.accessToken);
    notifyListeners();
  }
}
