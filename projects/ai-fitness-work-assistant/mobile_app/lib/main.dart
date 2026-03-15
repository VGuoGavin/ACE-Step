import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const AfwaApp());
}

class AfwaApp extends StatelessWidget {
  const AfwaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AFWA MVP',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue)),
      home: const LoginPage(),
    );
  }
}

class ApiClient {
  static const String baseUrl = 'http://localhost:8000';

  Future<Map<String, dynamic>> register(String email, String password) async {
    final res = await http.post(
      Uri.parse('$baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    if (res.statusCode >= 400) throw Exception(res.body);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> startActivity(String token, String userId, String type) async {
    final res = await http.post(
      Uri.parse('$baseUrl/activities/start'),
      headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
      body: jsonEncode({'user_id': userId, 'activity_type': type}),
    );
    if (res.statusCode >= 400) throw Exception(res.body);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> stopActivity(
    String token,
    String activityId,
    int seconds,
    double distance,
  ) async {
    final res = await http.post(
      Uri.parse('$baseUrl/activities/stop'),
      headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
      body: jsonEncode({
        'activity_id': activityId,
        'duration_seconds': seconds,
        'distance_km': distance,
      }),
    );
    if (res.statusCode >= 400) throw Exception(res.body);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> generateMusic(String token, String userId, String mode, String mood) async {
    final res = await http.post(
      Uri.parse('$baseUrl/music/generate'),
      headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
      body: jsonEncode({'user_id': userId, 'mode': mode, 'mood': mood}),
    );
    if (res.statusCode >= 400) throw Exception(res.body);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController(text: 'rookie@example.com');
  final _password = TextEditingController(text: '12345678');
  final _api = ApiClient();
  String _status = '';

  Future<void> _registerAndEnter() async {
    try {
      final auth = await _api.register(_email.text.trim(), _password.text.trim());
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => DashboardPage(
            token: auth['access_token'] as String,
            userId: auth['user_id'] as String,
          ),
        ),
      );
    } catch (e) {
      setState(() => _status = 'Register failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AFWA Login (MVP)')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email')),
            TextField(
              controller: _password,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
            ),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _registerAndEnter, child: const Text('Register & Continue')),
            const SizedBox(height: 12),
            Text(_status, style: const TextStyle(color: Colors.red)),
          ],
        ),
      ),
    );
  }
}

class DashboardPage extends StatefulWidget {
  final String token;
  final String userId;

  const DashboardPage({super.key, required this.token, required this.userId});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _api = ApiClient();
  String? _activityId;
  String _result = 'Ready';

  Future<void> _start(String type) async {
    final res = await _api.startActivity(widget.token, widget.userId, type);
    setState(() {
      _activityId = res['activity_id'] as String;
      _result = 'Started: ${res['activity_type']}';
    });
  }

  Future<void> _stop() async {
    if (_activityId == null) return;
    final res = await _api.stopActivity(widget.token, _activityId!, 1800, 3.2);
    setState(() => _result = 'Summary: ${res['summary']}');
  }

  Future<void> _music() async {
    final res = await _api.generateMusic(widget.token, widget.userId, 'working', 'focused');
    setState(() => _result = 'Music task queued: ${res['task_id']}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AFWA Dashboard')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Modes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Wrap(
              spacing: 8,
              children: [
                ElevatedButton(onPressed: () => _start('running'), child: const Text('Start Running')),
                ElevatedButton(onPressed: () => _start('reading'), child: const Text('Start Reading')),
                ElevatedButton(onPressed: () => _start('working'), child: const Text('Start Working')),
              ],
            ),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: _stop, child: const Text('Stop Activity + Summary')),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: _music, child: const Text('Generate Focus Music')),
            const SizedBox(height: 16),
            Text(_result),
          ],
        ),
      ),
    );
  }
}
