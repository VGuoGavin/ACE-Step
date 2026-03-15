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

  factory ActivityHistoryItem.fromJson(Map<String, dynamic> json) => ActivityHistoryItem(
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

  const MusicTaskHistoryItem({required this.id, required this.status, required this.provider});

  factory MusicTaskHistoryItem.fromJson(Map<String, dynamic> json) => MusicTaskHistoryItem(
    id: json['id'] as String,
    status: json['status'] as String,
    provider: json['provider'] as String,
  );
}
