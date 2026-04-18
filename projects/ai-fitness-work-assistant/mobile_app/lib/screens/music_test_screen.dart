import 'dart:async';

import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/history_item.dart';
import '../services/api_client.dart';
import '../state/app_state.dart';
import '../state/global_music_player.dart';

class MusicTestScreen extends StatefulWidget {
  final AppState state;
  const MusicTestScreen({super.key, required this.state});

  @override
  State<MusicTestScreen> createState() => _MusicTestScreenState();
}

class _MusicTestScreenState extends State<MusicTestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController(
    text: 'A focused work session with calm textures',
  );
  final _moodController = TextEditingController(text: 'focused');
  final _bpmController = TextEditingController(text: '110');
  int _durationSeconds = 60;
  String _selectedMode = 'working';
  bool _instrumental = true;
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  String? _currentStreamUrl;
  StreamSubscription<void>? _playerCompletionSub;
  final List<String> _savedTracks = [];

  @override
  void initState() {
    super.initState();
    widget.state.refreshHistory();
    _playerCompletionSub = _player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() => _isPlaying = false);
    });
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _moodController.dispose();
    _bpmController.dispose();
    _playerCompletionSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _handleGenerate() async {
    if (!_formKey.currentState!.validate()) return;
    final prompt = _descriptionController.text.trim();
    final mood = _moodController.text.trim();
    final bpm = int.tryParse(_bpmController.text) ?? 110;

    await widget.state.requestMusic(
      prompt: prompt,
      mode: _selectedMode,
      mood: mood.isNotEmpty ? mood : 'focused',
      instrumental: _instrumental,
      bpm: bpm.clamp(60, 220),
      durationSeconds: _durationSeconds.clamp(30, 90),
    );
  }

  Future<void> _playStream(String url) async {
    try {
      final path = await _downloadTempStream(url);
      await _player.stop();
      await _player.play(DeviceFileSource(path));
      if (!mounted) return;
      setState(() => _isPlaying = true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to play audio: ${error.toString()}')),
      );
    }
  }

  Future<String> _downloadTempStream(String url) async {
    final resolvedUrl = _resolveStreamUrl(url);
    final localPath = _extractLocalAudioPath(resolvedUrl);
    if (localPath != null && File(localPath).existsSync()) {
      return localPath;
    }

    final response = await http.get(Uri.parse(resolvedUrl));
    if (response.statusCode >= 400) {
      throw HttpException('HTTP ${response.statusCode}');
    }
    final dir = await getTemporaryDirectory();
    final fileName = 'afwa_temp_${DateTime.now().millisecondsSinceEpoch}.mp3';
    final filePath = p.join(dir.path, fileName);
    await File(filePath).writeAsBytes(response.bodyBytes);
    return filePath;
  }

  bool _isGeneratedMusicPath(String localPath) {
    return localPath.contains('/generated_music/');
  }

  bool _isAceStepCachePath(String localPath) {
    return localPath.contains('/.cache/acestep/tmp/api_audio/');
  }

  String _resolveStreamUrl(String url) {
    final normalized = GlobalMusicPlayer.rewriteDockerHost(url);
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasScheme) return normalized;
    final localPath = _extractLocalAudioPath(normalized);
    if (localPath == null) return normalized;
    final shouldProxy =
        _isGeneratedMusicPath(localPath) || _isAceStepCachePath(localPath);
    if (!shouldProxy) return normalized;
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

  String? _extractLocalAudioPath(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    if (!uri.path.endsWith('/v1/audio')) return null;
    final localPath = uri.queryParameters['path'];
    if (localPath == null || !localPath.startsWith('/')) return null;
    return localPath;
  }

  void _selStreamOnSelection() {
    if (_currentStreamUrl == null) return;
    _playStream(_currentStreamUrl!);
  }

  Future<void> _togglePlayback() async {
    if (_isPlaying) {
      await _player.pause();
      if (!mounted) return;
      setState(() => _isPlaying = false);
    } else if (_currentStreamUrl != null) {
      await _playStream(_currentStreamUrl!);
    }
  }

  Future<void> _downloadCurrentStream() async {
    if (_currentStreamUrl == null) return;
    final resolvedUrl = _resolveStreamUrl(_currentStreamUrl!);
    try {
      final tempPath = await _downloadTempStream(resolvedUrl);
      final dir = await getApplicationDocumentsDirectory();
      final fileName = 'afwa-${DateTime.now().millisecondsSinceEpoch}.mp3';
      final filePath = p.join(dir.path, fileName);
      await File(tempPath).copy(filePath);
      if (!mounted) return;
      setState(() => _savedTracks.insert(0, filePath));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Saved to $fileName')));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Download failed: ${error.toString()}')),
      );
    }
  }

  Future<void> _playLocalTrack(String path) async {
    try {
      await _player.stop();
      await _player.play(DeviceFileSource(path));
      if (!mounted) return;
      setState(() => _isPlaying = true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to play local file: ${error.toString()}'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final history = state.musicHistory;
    if (state.lastMusicStreamUrl != null &&
        state.lastMusicStreamUrl != _currentStreamUrl) {
      _currentStreamUrl = state.lastMusicStreamUrl;
      _isPlaying = false;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Music Lab'),
        backgroundColor: Colors.transparent,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _descriptionController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Describe the music you want',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _moodController,
                          decoration: const InputDecoration(
                            labelText: 'Mood',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _selectedMode,
                          items: const [
                            DropdownMenuItem(
                              value: 'working',
                              child: Text('Working'),
                            ),
                            DropdownMenuItem(
                              value: 'running',
                              child: Text('Running'),
                            ),
                            DropdownMenuItem(
                              value: 'reading',
                              child: Text('Reading'),
                            ),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Mode',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _selectedMode = value);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Duration: $_durationSeconds s',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      Slider(
                        value: _durationSeconds.toDouble(),
                        min: 30,
                        max: 90,
                        divisions: 12,
                        label: '$_durationSeconds s',
                        onChanged: (value) =>
                            setState(() => _durationSeconds = value.round()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _bpmController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'BPM',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final parsed = int.tryParse(value ?? '');
                      if (parsed == null || parsed < 60 || parsed > 220) {
                        return '60-220';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    value: _instrumental,
                    title: const Text('Instrumental only'),
                    onChanged: (value) => setState(() => _instrumental = value),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: state.musicRequestInProgress
                        ? null
                        : _handleGenerate,
                    child: state.musicRequestInProgress
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Generate Music'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Status: ${state.musicRequestStatus}',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Matched: ${(state.lastMatchedPoolCount ?? 0)}/${AppState.playlistTargetSize}',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: state.refillInProgress
                        ? Colors.orange.withValues(alpha: 0.18)
                        : Colors.green.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    state.refillInProgress
                        ? 'Refill: in progress'
                        : 'Refill: idle',
                    style: TextStyle(
                      color: state.refillInProgress
                          ? Colors.orangeAccent
                          : Colors.greenAccent,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            if (state.currentPoolName != null) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Playing cache: ${state.currentPoolName}',
                  style: const TextStyle(
                    color: Colors.cyanAccent,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
            if (state.lastMusicStreamUrl != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      'Stream: ${state.lastMusicStreamUrl}',
                      style: const TextStyle(color: Colors.cyanAccent),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _isPlaying
                          ? Icons.pause_circle_filled
                          : Icons.play_circle_filled,
                      color: Colors.cyanAccent,
                      size: 28,
                    ),
                    onPressed: () => _togglePlayback(),
                  ),
                  IconButton(
                    icon: const Icon(Icons.download, color: Colors.white70),
                    onPressed: _currentStreamUrl == null
                        ? null
                        : _downloadCurrentStream,
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, color: Colors.white70),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: state.lastMusicStreamUrl!),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Stream URL copied')),
                      );
                    },
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Recent Tasks',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: state.musicRequestInProgress
                      ? null
                      : state.refreshHistory,
                  tooltip: 'Refresh history',
                ),
              ],
            ),
            Expanded(
              child: history.isEmpty
                  ? const Center(
                      child: Text(
                        'No tasks yet',
                        style: TextStyle(color: Colors.white54),
                      ),
                    )
                  : ListView.separated(
                      itemCount: history.length,
                      separatorBuilder: (_, _) =>
                          const Divider(color: Colors.white12),
                      itemBuilder: (_, index) =>
                          _buildHistoryTile(history[index], context),
                    ),
            ),
            if (_savedTracks.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Saved tracks',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _savedTracks.length,
                separatorBuilder: (_, _) =>
                    const Divider(color: Colors.white12),
                itemBuilder: (_, index) {
                  final path = _savedTracks[index];
                  return ListTile(
                    title: Text(p.basename(path)),
                    subtitle: const Text(
                      'Tap to play',
                      style: TextStyle(fontSize: 12),
                    ),
                    trailing: IconButton(
                      icon: const Icon(
                        Icons.play_arrow,
                        color: Colors.cyanAccent,
                      ),
                      onPressed: () => _playLocalTrack(path),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryTile(MusicTaskHistoryItem item, BuildContext context) {
    final created =
        '${item.createdAt.hour.toString().padLeft(2, '0')}:${item.createdAt.minute.toString().padLeft(2, '0')}';
    return ListTile(
      onTap: item.streamUrl != null
          ? () {
              _currentStreamUrl = item.streamUrl;
              _selStreamOnSelection();
            }
          : null,
      title: Text(item.prompt, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        '${item.provider} • ${item.status.toUpperCase()} • $created',
        style: const TextStyle(color: Colors.white60, fontSize: 12),
      ),
      trailing: item.streamUrl != null
          ? TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: item.streamUrl!));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Stream URL copied')),
                );
              },
              child: const Text('Copy URL'),
            )
          : null,
    );
  }
}
