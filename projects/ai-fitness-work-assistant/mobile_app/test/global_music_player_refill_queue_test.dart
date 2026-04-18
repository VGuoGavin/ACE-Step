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
}
