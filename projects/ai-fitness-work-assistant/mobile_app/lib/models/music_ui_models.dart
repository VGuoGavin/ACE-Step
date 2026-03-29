class PlaylistCardItem {
  final String title;
  final String subtitle;
  final String coverUrl;
  /// When both null, [PlayerScreen] uses the default (unfiltered) pool, or session-based style if a scenario is active.
  /// When either is set, that filter is used (featured playlists).
  final String? poolScenario;
  final String? poolMood;

  const PlaylistCardItem({
    required this.title,
    required this.subtitle,
    required this.coverUrl,
    this.poolScenario,
    this.poolMood,
  });
}

/// Opens the full player with pool music: unfiltered by default, or session-matched style when [AppState.activeSessionScenario] is set.
const kDefaultPoolPlaylist = PlaylistCardItem(
  title: 'Mix for you',
  subtitle: 'From the music pool',
  coverUrl:
      'https://images.unsplash.com/photo-1511379938547-c1f69419868d?w=800',
);

const demoPlaylists = <PlaylistCardItem>[
  PlaylistCardItem(
    title: 'Today\'s Focus Mix',
    subtitle: 'Made for Rookie',
    coverUrl:
        'https://images.unsplash.com/photo-1511379938547-c1f69419868d?w=800',
    poolScenario: 'working',
    poolMood: 'focused',
  ),
  PlaylistCardItem(
    title: 'Deep Work',
    subtitle: 'Electronic + lo-fi',
    coverUrl:
        'https://images.unsplash.com/photo-1493225457124-a3eb161ffa5f?w=800',
    poolScenario: 'working',
    poolMood: 'driven',
  ),
  PlaylistCardItem(
    title: 'Evening Calm',
    subtitle: 'Wind down mode',
    coverUrl:
        'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?w=800',
    poolScenario: 'reading',
    poolMood: 'calm',
  ),
  PlaylistCardItem(
    title: 'Run Faster',
    subtitle: 'Cardio booster',
    coverUrl:
        'https://images.unsplash.com/photo-1517836357463-d25dfeac3438?w=800',
    poolScenario: 'running',
    poolMood: 'energized',
  ),
];
