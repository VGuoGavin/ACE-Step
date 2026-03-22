class PlaylistCardItem {
  final String title;
  final String subtitle;
  final String coverUrl;

  const PlaylistCardItem({
    required this.title,
    required this.subtitle,
    required this.coverUrl,
  });
}

const demoPlaylists = <PlaylistCardItem>[
  PlaylistCardItem(
    title: 'Today\'s Focus Mix',
    subtitle: 'Made for Rookie',
    coverUrl:
        'https://images.unsplash.com/photo-1511379938547-c1f69419868d?w=800',
  ),
  PlaylistCardItem(
    title: 'Deep Work',
    subtitle: 'Electronic + lo-fi',
    coverUrl:
        'https://images.unsplash.com/photo-1493225457124-a3eb161ffa5f?w=800',
  ),
  PlaylistCardItem(
    title: 'Evening Calm',
    subtitle: 'Wind down mode',
    coverUrl:
        'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?w=800',
  ),
  PlaylistCardItem(
    title: 'Run Faster',
    subtitle: 'Cardio booster',
    coverUrl:
        'https://images.unsplash.com/photo-1517836357463-d25dfeac3438?w=800',
  ),
];
