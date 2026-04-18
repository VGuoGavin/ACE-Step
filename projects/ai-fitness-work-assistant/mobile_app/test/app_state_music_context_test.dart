import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_app/state/app_state.dart';

void main() {
  group('AppState music context', () {
    test('builds normalized context key from mode and mood', () {
      final key = AppState.musicContextKey(mode: ' Running ', mood: ' Energized ');

      expect(key, equals('running|energized'));
    });

    test('resets history when context changes', () {
      final shouldReset = AppState.shouldResetHistoryForMusicContext(
        previousContextKey: 'running|energized',
        nextContextKey: 'workout|driven',
      );

      expect(shouldReset, isTrue);
    });

    test('does not reset on first request without prior context', () {
      final shouldReset = AppState.shouldResetHistoryForMusicContext(
        previousContextKey: null,
        nextContextKey: 'running|energized',
      );

      expect(shouldReset, isFalse);
    });

    test('does not reset when context is unchanged', () {
      final shouldReset = AppState.shouldResetHistoryForMusicContext(
        previousContextKey: 'running|energized',
        nextContextKey: 'running|energized',
      );

      expect(shouldReset, isFalse);
    });
  });
}
