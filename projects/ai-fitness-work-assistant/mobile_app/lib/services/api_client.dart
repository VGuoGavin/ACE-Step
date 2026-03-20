import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/auth_session.dart';
import '../models/history_item.dart';

class ApiClient {
  static const String baseUrl = String.fromEnvironment('AFWA_API', defaultValue: 'http://127.0.0.1:8000');

  Future<AuthSession> register(String email, String password, {String? displayName}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password, 'display_name': displayName}),
    );
    if (res.statusCode >= 400) throw Exception(res.body);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return AuthSession(accessToken: body['access_token'] as String, userId: body['user_id'] as String);
  }

  Future<AuthSession> login(String email, String password) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    if (res.statusCode >= 400) throw Exception(res.body);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return AuthSession(accessToken: body['access_token'] as String, userId: body['user_id'] as String);
  }

  Future<String> startActivity(String token, String userId, String type) async {
    final res = await http.post(
      Uri.parse('$baseUrl/activities/start'),
      headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
      body: jsonEncode({'user_id': userId, 'activity_type': type}),
    );
    if (res.statusCode >= 400) throw Exception(res.body);
    return (jsonDecode(res.body) as Map<String, dynamic>)['activity_id'] as String;
  }

  Future<String> stopActivity(String token, String activityId, int seconds, double distance) async {
    final res = await http.post(
      Uri.parse('$baseUrl/activities/stop'),
      headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
      body: jsonEncode({'activity_id': activityId, 'duration_seconds': seconds, 'distance_km': distance}),
    );
    if (res.statusCode >= 400) throw Exception(res.body);
    return (jsonDecode(res.body) as Map<String, dynamic>)['summary'] as String;
  }

  Future<String> generateMusic(String token, String userId) async {
    final res = await http.post(
      Uri.parse('$baseUrl/music/generate'),
      headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
      body: jsonEncode({'user_id': userId, 'mode': 'working', 'mood': 'focused'}),
    );
    if (res.statusCode >= 400) throw Exception(res.body);
    return (jsonDecode(res.body) as Map<String, dynamic>)['task_id'] as String;
  }

  Future<List<ActivityHistoryItem>> activitiesHistory(String token) async {
    final res = await http.get(
      Uri.parse('$baseUrl/activities/history?page=1&page_size=20'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode >= 400) throw Exception(res.body);
    final items = (jsonDecode(res.body) as Map<String, dynamic>)['items'] as List<dynamic>;
    return items.map((item) => ActivityHistoryItem.fromJson(item as Map<String, dynamic>)).toList();
  }

  Future<List<MusicTaskHistoryItem>> musicHistory(String token) async {
    final res = await http.get(
      Uri.parse('$baseUrl/music/history?page=1&page_size=20'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode >= 400) throw Exception(res.body);
    final items = (jsonDecode(res.body) as Map<String, dynamic>)['items'] as List<dynamic>;
    return items.map((item) => MusicTaskHistoryItem.fromJson(item as Map<String, dynamic>)).toList();
  }
}
