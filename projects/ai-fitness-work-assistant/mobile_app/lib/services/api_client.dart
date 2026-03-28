import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/auth_session.dart';
import '../models/history_item.dart';

class ApiException implements Exception {
  final int statusCode;
  final String method;
  final Uri url;
  final String message;
  final String body;

  ApiException({
    required this.statusCode,
    required this.method,
    required this.url,
    required this.message,
    required this.body,
  });

  @override
  String toString() => 'ApiException($statusCode $method $url): $message';
}

class MusicGenerateResult {
  final String taskId;
  final String prompt;
  final String provider;
  final bool fromPool;
  final String? poolStreamUrl;
  final String? poolName;

  MusicGenerateResult({
    required this.taskId,
    required this.prompt,
    required this.provider,
    required this.fromPool,
    this.poolStreamUrl,
    this.poolName,
  });

  factory MusicGenerateResult.fromJson(Map<String, dynamic> json) {
    final pool = json['pool_entry'] as Map<String, dynamic>?;
    return MusicGenerateResult(
      taskId: json['task_id'] as String,
      prompt: json['prompt'] as String,
      provider: json['provider'] as String,
      fromPool: json['from_pool'] as bool,
      poolStreamUrl: pool?['stream_url'] as String?,
      poolName: pool?['name'] as String?,
    );
  }
}

class ApiClient {
  static const String _defaultBaseUrl = 'http://127.0.0.1:8000';
  static const String _rawBaseUrl = String.fromEnvironment(
    'AFWA_API',
    defaultValue: _defaultBaseUrl,
  );

  static String get baseUrl {
    final trimmed = _rawBaseUrl.trim();
    if (trimmed.isEmpty) return _defaultBaseUrl;
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null || parsed.scheme.isEmpty || parsed.host.isEmpty) {
      return _defaultBaseUrl;
    }
    return trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
  }

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Never _throwIfError(
    http.Response res, {
    required String method,
    required Uri url,
  }) {
    if (res.statusCode < 400) {
      throw StateError('_throwIfError called for non-error response');
    }

    final rawBody = utf8.decode(res.bodyBytes);
    String message = rawBody.trim();
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map<String, dynamic>) {
        final dynamic candidate =
            decoded['detail'] ??
            decoded['message'] ??
            decoded['error'] ??
            decoded['errors'];
        if (candidate is String && candidate.trim().isNotEmpty) {
          message = candidate.trim();
        } else if (candidate != null) {
          message = candidate.toString();
        }
      }
    } catch (_) {
      // keep raw body as message
    }

    throw ApiException(
      statusCode: res.statusCode,
      method: method,
      url: url,
      message: message.isEmpty ? 'Request failed' : message,
      body: rawBody,
    );
  }

  Future<AuthSession> register(
    String email,
    String password, {
    String? displayName,
  }) async {
    final url = _uri('/auth/register');
    final res = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'password': password,
        'display_name': displayName,
      }),
    );
    if (res.statusCode >= 400) _throwIfError(res, method: 'POST', url: url);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return AuthSession(
      accessToken: body['access_token'] as String,
      userId: body['user_id'] as String,
    );
  }

  Future<AuthSession> login(String email, String password) async {
    final url = _uri('/auth/login');
    final res = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    if (res.statusCode >= 400) _throwIfError(res, method: 'POST', url: url);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return AuthSession(
      accessToken: body['access_token'] as String,
      userId: body['user_id'] as String,
    );
  }

  Future<String> startActivity(String token, String userId, String type) async {
    final url = _uri('/activities/start');
    final res = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'user_id': userId, 'activity_type': type}),
    );
    if (res.statusCode >= 400) _throwIfError(res, method: 'POST', url: url);
    return (jsonDecode(res.body) as Map<String, dynamic>)['activity_id']
        as String;
  }

  Future<String> stopActivity(
    String token,
    String activityId,
    int seconds,
    double distance,
  ) async {
    final url = _uri('/activities/stop');
    final res = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'activity_id': activityId,
        'duration_seconds': seconds,
        'distance_km': distance,
      }),
    );
    if (res.statusCode >= 400) _throwIfError(res, method: 'POST', url: url);
    return (jsonDecode(res.body) as Map<String, dynamic>)['summary'] as String;
  }

  Future<MusicGenerateResult> generateMusic(
    String token,
    String userId, {
    String mode = 'working',
    String mood = 'focused',
    bool instrumental = true,
    int bpm = 120,
    int durationSeconds = 120,
    String? description,
  }) async {
    final payload = {
      'user_id': userId,
      'mode': mode,
      'mood': mood,
      'instrumental': instrumental,
      'bpm': bpm,
      'duration_seconds': durationSeconds,
    };
    if (description != null && description.trim().isNotEmpty) {
      payload['description'] = description.trim();
    }

    final url = _uri('/music/generate');
    final res = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(payload),
    );
    if (res.statusCode >= 400) _throwIfError(res, method: 'POST', url: url);
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return MusicGenerateResult.fromJson(body);
  }

  Future<List<ActivityHistoryItem>> activitiesHistory(String token) async {
    final url = _uri('/activities/history?page=1&page_size=20');
    final res = await http.get(
      url,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode >= 400) _throwIfError(res, method: 'GET', url: url);
    final items =
        (jsonDecode(res.body) as Map<String, dynamic>)['items']
            as List<dynamic>;
    return items
        .map(
          (item) => ActivityHistoryItem.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<List<MusicTaskHistoryItem>> musicHistory(String token) async {
    final url = _uri('/music/history?page=1&page_size=20');
    final res = await http.get(
      url,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode >= 400) _throwIfError(res, method: 'GET', url: url);
    final items =
        (jsonDecode(res.body) as Map<String, dynamic>)['items']
            as List<dynamic>;
    return items
        .map(
          (item) => MusicTaskHistoryItem.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<MusicTaskHistoryItem> musicTaskStatus(
    String token,
    String taskId,
  ) async {
    final url = _uri('/music/tasks/$taskId');
    final res = await http.get(
      url,
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode >= 400) _throwIfError(res, method: 'GET', url: url);
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return MusicTaskHistoryItem.fromJson({
      'id': data['task_id'],
      'status': data['status'],
      'provider': data['provider'],
      'prompt': data['prompt'],
      'stream_url': data['stream_url'],
      'error_message': data['error_message'],
      'created_at': data['created_at'],
      'completed_at': data['completed_at'],
    });
  }
}
