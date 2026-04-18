import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_app/state/global_music_player.dart';

void main() {
  group('GlobalMusicPlayer.computeCrossfadeVolumes', () {
    test('uses equal-power curve at midpoint for natural transition', () {
      final (from, to) = GlobalMusicPlayer.computeCrossfadeVolumes(0.5);

      expect(from, closeTo(0.7071, 0.01));
      expect(to, closeTo(0.7071, 0.01));
    });

    test('clamps progress and keeps volumes bounded', () {
      final (fromLow, toLow) = GlobalMusicPlayer.computeCrossfadeVolumes(-1);
      final (fromHigh, toHigh) = GlobalMusicPlayer.computeCrossfadeVolumes(2);

      expect(fromLow, closeTo(1.0, 0.0001));
      expect(toLow, closeTo(0.0, 0.0001));
      expect(fromHigh, closeTo(0.0, 0.0001));
      expect(toHigh, closeTo(1.0, 0.0001));
    });
  });

  group('GlobalMusicPlayer.shouldStartOverlapTransition', () {
    test('returns true when playback enters overlap window', () {
      final shouldStart = GlobalMusicPlayer.shouldStartOverlapTransition(
        duration: const Duration(seconds: 60),
        position: const Duration(seconds: 56),
        overlap: const Duration(seconds: 5),
      );

      expect(shouldStart, isTrue);
    });

    test('returns false when still outside overlap window', () {
      final shouldStart = GlobalMusicPlayer.shouldStartOverlapTransition(
        duration: const Duration(seconds: 60),
        position: const Duration(seconds: 40),
        overlap: const Duration(seconds: 5),
      );

      expect(shouldStart, isFalse);
    });

    test('returns false without known track duration', () {
      final shouldStart = GlobalMusicPlayer.shouldStartOverlapTransition(
        duration: null,
        position: const Duration(seconds: 40),
        overlap: const Duration(seconds: 5),
      );

      expect(shouldStart, isFalse);
    });

    test('returns false when track is shorter than overlap window', () {
      final shouldStart = GlobalMusicPlayer.shouldStartOverlapTransition(
        duration: const Duration(seconds: 4),
        position: const Duration(seconds: 2),
        overlap: const Duration(seconds: 5),
      );

      expect(shouldStart, isFalse);
    });
  });
}
