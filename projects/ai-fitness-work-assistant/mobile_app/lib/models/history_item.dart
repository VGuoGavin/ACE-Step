class ActivityHistoryItem {
  final String id;
  final String activityType;
  final int durationSeconds;
  final double distanceKm;

  const ActivityHistoryItem({
    required this.id,
    required this.activityType,
    required this.durationSeconds,
    required this.distanceKm,
  });

  factory ActivityHistoryItem.fromJson(Map<String, dynamic> json) =>
      ActivityHistoryItem(
        id: json['id'] as String,
        activityType: json['activity_type'] as String,
        durationSeconds: (json['duration_seconds'] ?? 0) as int,
        distanceKm: (json['distance_km'] ?? 0).toDouble(),
      );
}

class MusicTaskHistoryItem {
  final String id;
  final String status;
  final String provider;
  final String prompt;
  final String? streamUrl;
  final String? errorMessage;
  final DateTime createdAt;
  final DateTime? completedAt;

  const MusicTaskHistoryItem({
    required this.id,
    required this.status,
    required this.provider,
    required this.prompt,
    required this.createdAt,
    this.streamUrl,
    this.errorMessage,
    this.completedAt,
  });

  factory MusicTaskHistoryItem.fromJson(Map<String, dynamic> json) {
    DateTime? parseTimestamp(dynamic value) {
      if (value == null) return null;
      if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    final createdAt = parseTimestamp(json['created_at']) ?? DateTime.now();
    return MusicTaskHistoryItem(
      id: json['id'] as String,
      status: json['status'] as String,
      provider: json['provider'] as String,
      prompt: json['prompt'] as String? ?? '',
      streamUrl: json['stream_url'] as String?,
      errorMessage: json['error_message'] as String?,
      createdAt: createdAt,
      completedAt: parseTimestamp(json['completed_at']),
    );
  }

  factory MusicTaskHistoryItem.fromPoolBrowseJson(Map<String, dynamic> json) {
    DateTime? parseTimestamp(dynamic value) {
      if (value == null) return null;
      if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    final name = json['name'] as String?;
    final prompt = json['prompt'] as String? ?? '';
    final label = name != null && name.isNotEmpty ? '$name · $prompt' : prompt;
    return MusicTaskHistoryItem(
      id: json['id'] as String,
      status: json['status'] as String? ?? 'completed',
      provider: json['provider'] as String? ?? 'pool',
      prompt: label,
      streamUrl: json['stream_url'] as String?,
      errorMessage: null,
      createdAt: parseTimestamp(json['created_at']) ?? DateTime.now(),
      completedAt: parseTimestamp(json['completed_at']),
    );
  }
}
