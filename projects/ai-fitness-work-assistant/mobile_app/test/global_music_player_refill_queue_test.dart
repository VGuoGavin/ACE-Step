import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_app/state/global_music_player.dart';

void main() {
  group('GlobalMusicPlayer.reorderForSeamlessRefill', () {
    test('inserts new refill track right after current track', () {
      final reordered = GlobalMusicPlayer.reorderForSeamlessRefill<String>(
        existingQueue: const ['a', 'b', 'c'],
        incomingQueue: const ['x', 'a', 'b', 'c'],
        currentActiveKey: 'a',
        keyOf: (item) => item,
      );

      expect(reordered, equals(const ['a', 'x', 'b', 'c']));
    });

    test('inserts multiple newcomers after current while preserving their order', () {
      final reordered = GlobalMusicPlayer.reorderForSeamlessRefill<String>(
        existingQueue: const ['a', 'b', 'c'],
        incomingQueue: const ['x', 'y', 'a', 'b', 'c'],
        currentActiveKey: 'a',
        keyOf: (item) => item,
      );

      expect(reordered, equals(const ['a', 'x', 'y', 'b', 'c']));
    });

    test('returns incoming order when there are no newcomers', () {
      final reordered = GlobalMusicPlayer.reorderForSeamlessRefill<String>(
        existingQueue: const ['a', 'b', 'c'],
        incomingQueue: const ['a', 'b', 'c'],
        currentActiveKey: 'b',
        keyOf: (item) => item,
      );

      expect(reordered, equals(const ['a', 'b', 'c']));
    });

    test('returns incoming order when current active key is missing', () {
      final reordered = GlobalMusicPlayer.reorderForSeamlessRefill<String>(
        existingQueue: const ['a', 'b', 'c'],
        incomingQueue: const ['x', 'a', 'b', 'c'],
        currentActiveKey: 'z',
        keyOf: (item) => item,
      );

      expect(reordered, equals(const ['x', 'a', 'b', 'c']));
    });
  });

  group('GlobalMusicPlayer.shouldPreserveQueueOnRefill', () {
    test('true while playing with preservePlayback enabled', () {
      final shouldPreserve = GlobalMusicPlayer.shouldPreserveQueueOnRefill(
        preservePlayback: true,
        isPlaying: true,
        currentActiveUrl: null,
        hasExistingQueue: true,
        hasIncomingQueue: true,
      );

      expect(shouldPreserve, isTrue);
    });

    test('true when paused but has active url', () {
      final shouldPreserve = GlobalMusicPlayer.shouldPreserveQueueOnRefill(
        preservePlayback: true,
        isPlaying: false,
        currentActiveUrl: 'stream://current',
        hasExistingQueue: true,
        hasIncomingQueue: true,
      );

      expect(shouldPreserve, isTrue);
    });

    test('false when no active playback context', () {
      final shouldPreserve = GlobalMusicPlayer.shouldPreserveQueueOnRefill(
        preservePlayback: true,
        isPlaying: false,
        currentActiveUrl: null,
        hasExistingQueue: true,
        hasIncomingQueue: true,
      );

      expect(shouldPreserve, isFalse);
    });
  });
}
