import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_app/state/global_music_player.dart';

void main() {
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
