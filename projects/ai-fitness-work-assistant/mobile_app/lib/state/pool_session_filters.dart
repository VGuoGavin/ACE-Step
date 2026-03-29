/// Maps an [activeSessionScenario] string (from [AppState.startActivity]) to
/// music pool API filters. Returns null for unfiltered default pool.
({String scenario, String mood})? poolFiltersForActiveScenario(
  String? activeSessionScenario,
) {
  final raw = activeSessionScenario;
  if (raw == null || raw.trim().isEmpty) return null;
  switch (raw.trim().toLowerCase()) {
    case 'running':
      return (scenario: 'running', mood: 'energized');
    case 'workout':
      return (scenario: 'working', mood: 'driven');
    case 'work':
    case 'working':
      return (scenario: 'working', mood: 'focused');
    case 'reading':
      return (scenario: 'reading', mood: 'calm');
    default:
      return null;
  }
}
