import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_app/state/pool_session_filters.dart';

void main() {
  test('workout scenario maps to workout-driven filters', () {
    final filters = poolFiltersForActiveScenario('Workout');

    expect(filters, isNotNull);
    expect(filters!.scenario, equals('workout'));
    expect(filters.mood, equals('driven'));
  });
}
