import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_app/models/history_item.dart';
import 'package:mobile_app/state/app_state.dart';

MusicTaskHistoryItem _history(String id, {String? streamUrl, String prompt = 'mix'}) {
  return MusicTaskHistoryItem(
    id: id,
    provider: 'pool',
    prompt: prompt,
    status: 'pooled',
    streamUrl: streamUrl,
    errorMessage: null,
    createdAt: DateTime(2026, 1, 1),
    completedAt: DateTime(2026, 1, 1),
  );
}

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

    test('switching context caches previous scenario state', () async {
      final state = AppState();
      await state.activateMusicContext(mode: 'running', mood: 'energized');
      state.musicHistory = [_history('run-1')];
      state.lastMusicStreamUrl = 'stream://running';
      state.currentPoolName = 'Run Mix';
      state.musicRequestStatus = 'Running status';

      await state.activateMusicContext(mode: 'workout', mood: 'driven');

      expect(state.activeMusicContextKey, equals('workout|driven'));
      expect(state.cachedMusicContextCount, equals(1));
      expect(state.musicHistory, isEmpty);
      expect(state.lastMusicStreamUrl, isNull);
      expect(state.currentPoolName, isNull);
    });

    test('returning to scenario restores cached queue metadata', () async {
      final state = AppState();
      await state.activateMusicContext(mode: 'running', mood: 'energized');
      state.musicHistory = [_history('run-1')];
      state.lastMusicStreamUrl = 'stream://running';
      state.currentPoolName = 'Run Mix';
      state.musicRequestStatus = 'Running status';

      await state.activateMusicContext(mode: 'workout', mood: 'driven');
      state.musicHistory = [_history('work-1')];
      state.lastMusicStreamUrl = 'stream://workout';
      state.currentPoolName = 'Workout Mix';
      state.musicRequestStatus = 'Workout status';

      await state.activateMusicContext(mode: 'running', mood: 'energized');

      expect(state.activeMusicContextKey, equals('running|energized'));
      expect(state.musicHistory.map((e) => e.id), equals(['run-1']));
      expect(state.lastMusicStreamUrl, equals('stream://running'));
      expect(state.currentPoolName, equals('Run Mix'));
      expect(state.musicRequestStatus, equals('Running status'));
    });

    test('retainOnlyGeneratedRefillEntries keeps only generated stream url', () {
      final task = _history('task-1', streamUrl: 'stream://generated', prompt: 'new');
      final filtered = AppState.retainOnlyGeneratedRefillEntries(
        task: task,
        playlistHistory: [
          _history('pool-1', streamUrl: 'stream://pool1'),
          _history('pool-2', streamUrl: 'stream://pool2'),
          _history('generated', streamUrl: 'stream://generated'),
        ],
      );

      expect(filtered.map((e) => e.streamUrl), equals(['stream://generated']));
    });

    test('retainOnlyGeneratedRefillEntries drops playlist when task stream empty', () {
      final task = _history('task-1', streamUrl: null, prompt: 'new');
      final filtered = AppState.retainOnlyGeneratedRefillEntries(
        task: task,
        playlistHistory: [
          _history('pool-1', streamUrl: 'stream://pool1'),
        ],
      );

      expect(filtered, isEmpty);
    });
  });
}
