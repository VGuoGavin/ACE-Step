# AI Fitness Work Assistant Maturity Roadmap

> For Hermes: execute in small PR-sized slices (backend contract hardening -> frontend UX synchronization -> reliability/ops -> quality gates).

Goal: make the product production-stable for pool-first + async generation with clear UX, safer operations, and measurable quality.

## Maturity principles
- Prefer deterministic behavior over hidden heuristics.
- Every async flow must be observable (status + reason + timestamps).
- Frontend and backend contracts must be explicit and version-safe.
- Add tests before regressions happen.

---

## Phase 1 (Now): Contract and UX hardening
Status: In progress

1) Backend contract stabilization
- Keep response fields stable for `/music/generate`:
  - `task_id`, `status`, `provider`, `from_pool`, `reused_task`, `activity_id`, `pool_entries`
- Keep `/music/tasks/{id}` status lifecycle stable:
  - `queued` -> `processing` -> `completed|failed|cancelled`

2) Frontend request flow (pool-first + refill)
- If `from_pool=true`:
  - play pool immediately,
  - still continue polling when `status!=completed`.
- Show explicit state copy:
  - cached playback started,
  - refill in progress,
  - reused task,
  - cancelled / failed reason.

3) Playlist refill behavior
- Treat matched pool count as current capacity signal.
- When below target, queue burst refill tasks with cap.

Acceptance criteria
- User hears music fast from pool.
- Refill progress remains visible.
- No false “done” state while backend is still filling.

---

## Phase 2: Reliability and operational safety

1) Configurability
- Move hardcoded runtime knobs to config/env:
  - playlist target size,
  - burst refill cap,
  - polling timeout/interval.

2) Idempotency and dedup
- Maintain strict idempotency for primary request.
- Ensure burst child tasks cannot duplicate stored pool entries.

3) Cancellation correctness
- Ensure stop-activity cancellation reflects quickly in UI and worker side effects are blocked.

Acceptance criteria
- Behavior can be tuned without code changes.
- Repeated taps and network retries do not cause runaway generation.

---

## Phase 3: Quality gates + regression prevention

1) Backend tests
- Expand API tests for:
  - reused task + burst combinations,
  - cancellation during burst windows,
  - history/task-status consistency.

2) Frontend tests
- Add state-level tests for requestMusic transitions:
  - pool+queued,
  - pooled+completed,
  - failed/cancelled,
  - timeout background mode.

3) CI checks
- Backend: `pytest` target suites + lint.
- Frontend: `flutter analyze` + focused tests.

Acceptance criteria
- Core generation lifecycle is covered by automated tests.
- Contract regressions are caught before release.

---

## Phase 4: Product polish and observability

1) UX telemetry surfaces
- Show matched count / target count in Music Lab.
- Show “active refill tasks” count during polling.

2) Developer observability
- Add structured log markers for request fingerprint and task lineage.
- Add a lightweight troubleshooting guide for support/debug.

3) Release checklist
- Migration applied,
- worker healthy,
- refill smoke test,
- stop-activity cancellation smoke test.

Acceptance criteria
- Team can diagnose failures in minutes, not hours.
- Users understand what the system is doing.

---

## Execution order recommendation
1) Finish Phase 1 UI indicators (matched count / target + refill badge).
2) Phase 2 configurability of refill knobs.
3) Phase 3 frontend state tests.
4) Phase 4 observability + runbook.

## Immediate next slice
- Add frontend visible counters:
  - `Matched: N/20`
  - `Refill: in progress` when queued/processing.
- Keep queue playable while refill continues in background.
