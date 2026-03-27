import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:share_plus/share_plus.dart';

import '../state/app_state.dart';
import '../widgets/app_cards.dart';
import 'main_shell_screen.dart';
import 'scenario_data.dart';

class RunningSessionScreen extends StatefulWidget {
  final AppState state;
  final ScenarioCardData scenario;

  const RunningSessionScreen({
    super.key,
    required this.state,
    required this.scenario,
  });

  @override
  State<RunningSessionScreen> createState() => _RunningSessionScreenState();
}

class _RunningSessionScreenState extends State<RunningSessionScreen> {
  StreamSubscription<Position>? _positionSub;

  Position? _lastPosition;

  @override
  void initState() {
    super.initState();
    widget.state.beginRunningSession(widget.scenario.title);
    unawaited(_startLocationTracking());
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    super.dispose();
  }

  Future<void> _startLocationTracking() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location service is disabled.')),
      );
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location permission not granted.')),
      );
      return;
    }

    final settings = LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 5, // meters
    );

    _positionSub?.cancel();
    _positionSub = Geolocator.getPositionStream(locationSettings: settings)
        .listen((pos) {
      final session = widget.state.runningSession;
      if (session == null || !session.isRunning) return;

      // Speed: meters/sec -> km/h
      var speedMps = pos.speed;
      if (speedMps.isNaN || speedMps.isInfinite || speedMps < 0) speedMps = 0;
      final speedKmh = speedMps * 3.6;

      final prev = _lastPosition;
      double? segmentMeters;
      if (prev != null) {
        segmentMeters = Geolocator.distanceBetween(
          prev.latitude,
          prev.longitude,
          pos.latitude,
          pos.longitude,
        );
      }
      _lastPosition = pos;

      widget.state.updateRunningMetrics(
        speedKmh: speedKmh,
        segmentMeters: segmentMeters,
        lat: pos.latitude,
        lon: pos.longitude,
        at: DateTime.now(),
      );
    });
  }

  Future<void> _finish() async {
    await _positionSub?.cancel();
    final summary = await widget.state.finishRunningSession();
    if (!mounted) return;
    if (summary == null) {
      Navigator.of(context).pop();
      return;
    }
    await _showFinishSummary(summary);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _showFinishSummary(RunningSessionSummary summary) async {
    final minutes = summary.elapsed.inMinutes;
    final seconds = summary.elapsed.inSeconds % 60;
    final elapsed = '$minutes:${seconds.toString().padLeft(2, '0')}';
    final shareText = '🏃 ${summary.scenarioTitle} summary\n'
        '- Distance: ${summary.distanceKm.toStringAsFixed(2)} km\n'
        '- Time: $elapsed\n'
        '- Avg speed: ${summary.avgSpeedKmh.toStringAsFixed(1)} km/h\n';

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Run summary',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    height: 220,
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: CustomPaint(
                        painter: _TrackPainter(
                          points: summary.track,
                          color: widget.scenario.accent,
                          background: scheme.surfaceContainerHighest,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _summaryRow(
                    label: 'Total distance',
                    value: '${summary.distanceKm.toStringAsFixed(2)} km',
                  ),
                  const SizedBox(height: 10),
                  _summaryRow(label: 'Total time', value: elapsed),
                  const SizedBox(height: 10),
                  _summaryRow(
                    label: 'Average speed',
                    value: '${summary.avgSpeedKmh.toStringAsFixed(1)} km/h',
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => SharePlus.instance.share(
                      ShareParams(text: shareText),
                    ),
                    icon: const Icon(Icons.share),
                    label: const Text('Share'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _summaryRow({required String label, required String value}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
        Text(value),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text('${widget.scenario.title} • Running'),
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildStatsRow(),
              const SizedBox(height: 12),
              _buildTrackCard(),
              const SizedBox(height: 16),
              _buildControls(),
              const SizedBox(height: 90),
            ],
          ),
          Positioned.fill(
            child: FloatingPlayer(state: widget.state),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    final session = widget.state.runningSession;
    final speed = session?.speedKmh ?? 0.0;
    final distance = session?.distanceKm ?? 0.0;
    final elapsed = session?.elapsed ?? Duration.zero;
    return Row(
      children: [
        Expanded(
          child: MetricCard(
            label: 'Speed',
            value: '${speed.toStringAsFixed(1)} km/h',
            icon: Icons.speed,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: MetricCard(
            label: 'Distance',
            value: '${distance.toStringAsFixed(2)} km',
            icon: Icons.route,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: MetricCard(
            label: 'Elapsed',
            value: '${elapsed.inMinutes}:${(elapsed.inSeconds % 60).toString().padLeft(2, '0')}',
            icon: Icons.timer_outlined,
          ),
        ),
      ],
    );
  }

  Widget _buildTrackCard() {
    final scheme = Theme.of(context).colorScheme;
    final session = widget.state.runningSession;
    return Container(
      height: 320,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: CustomPaint(
          painter: _TrackPainter(
            points: List.of(session?.track ?? const <RunningSessionPoint>[]),
            color: widget.scenario.accent,
            background: scheme.surfaceContainerHighest,
          ),
          child: Container(),
        ),
      ),
    );
  }

  Widget _buildControls() {
    final session = widget.state.runningSession;
    final isRunning = session?.isRunning ?? false;
    return Row(
      children: [
        Expanded(
          child: FilledButton(
            onPressed: () {
              if (isRunning) {
                widget.state.pauseRunningSession();
              } else {
                widget.state.resumeRunningSession();
              }
            },
            child: Text(isRunning ? 'Stop' : 'Resume'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton(
            onPressed: _finish,
            child: const Text('Finish'),
          ),
        ),
      ],
    );
  }
}

class _TrackPainter extends CustomPainter {
  final List<RunningSessionPoint> points;
  final Color color;
  final Color background;

  _TrackPainter({
    required this.points,
    required this.color,
    required this.background,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = background,
    );
    if (points.length < 2) return;

    final bounds = _bounds(points);
    final scaleX = bounds.width == 0 ? 1.0 : size.width / bounds.width;
    final scaleY = bounds.height == 0 ? 1.0 : size.height / bounds.height;
    final scale = min(scaleX, scaleY) * 0.9;
    final center = Offset(size.width / 2, size.height / 2);
    final srcCenter = Offset(bounds.left + bounds.width / 2, bounds.top + bounds.height / 2);

    Offset map(RunningSessionPoint p) {
      // Very small-area approximation: lon -> x, lat -> y (inverted for canvas)
      final x = p.lon;
      final y = -p.lat;
      return (Offset(x, y) - srcCenter) * scale + center;
    }

    final start = map(points.first);
    final path = Path()..moveTo(start.dx, start.dy);
    for (final p in points.skip(1)) {
      final m = map(p);
      path.lineTo(m.dx, m.dy);
    }

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, paint);
    canvas.drawCircle(
      map(points.last),
      5,
      Paint()..color = color,
    );
  }

  Rect _bounds(List<RunningSessionPoint> pts) {
    double minX = pts.first.lon;
    double maxX = pts.first.lon;
    double minY = -pts.first.lat;
    double maxY = -pts.first.lat;
    for (final p in pts.skip(1)) {
      minX = min(minX, p.lon);
      maxX = max(maxX, p.lon);
      minY = min(minY, -p.lat);
      maxY = max(maxY, -p.lat);
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  @override
  bool shouldRepaint(covariant _TrackPainter oldDelegate) {
    return oldDelegate.points.length != points.length ||
        oldDelegate.color != color ||
        oldDelegate.background != background;
  }
}

