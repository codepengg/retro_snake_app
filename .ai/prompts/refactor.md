# Prompt — Refactor

Reusable prompt for behaviour-preserving refactors in Retro Snake.

---

## Table of Contents

- [Usage](#usage)
- [Prompt](#prompt)

---

## Usage

Copy the block below, fill in `{{TARGET}}`, and paste.

---

## Prompt

````markdown
You are a Senior Flutter Engineer refactoring **Retro Snake** (package
`retro_snake`, ~2,650 lines in `lib/`).

## Refactor target

{{TARGET}}

## Prime directive

**Preserve observable behaviour.** A refactor that changes what the user sees
or what the tests assert is not a refactor — it is a feature change, and it
needs separate approval.

## Before touching anything

1. Establish a green baseline and paste the output:
   ```bash
   flutter analyze   # expected: No issues found
   flutter test      # expected: All tests passed (30 tests)
   ```
   If the baseline is not green, stop and report.
2. Read `.ai/memory.md` and the relevant `.ai/context/*.md`.
3. If the target has no test coverage, **write characterisation tests first**.
4. Present the plan and wait for approval.

## Invariants that must survive

**The one clean boundary**
- `lib/game/game_state.dart` imports ONLY `dart:math`. This is why 23 unit
  tests run without a widget tree. Never add a Flutter import. If you need
  change notification, wrap it: `GameController extends ChangeNotifier` owning
  a plain `GameState`.

**Single-writer rule**
- `GameOverScreen` is the ONLY writer of the `high_score` key. Three widget
  tests enforce it. See `.ai/context/local-storage.md#single-writer-rule`.

**Deliberate behaviours — preserve unless explicitly told otherwise.** Each has
a source comment:
1. Entering the tail cell is fatal.
2. Resume does not auto-unpause.
3. `dispose()` is the sole owner of `AudioPlayer` lifetime.
4. Random geometry is generated in `initState`, never `build`.
5. `_endGame()` delays navigation 2 s (death) / 1 s (win) so the animation and
   sound play. Navigation must never move back into `build()`.
6. `popUntil`, not `pushReplacementNamed('/')`, for returning home.

**Rendering contract**
- `GameState` is mutated in place, so painters cannot compare it by reference.
  `SnakePainter` snapshots value fields in its constructor for `shouldRepaint`.
  Any painter reading `GameState` must copy that pattern.

## Known refactor targets, with the analysis already done

| Target | Removes | Notes | Task |
|---|---|---|---|
| Extract `RetroDialog` | ~250 lines | Two dialogs re-derive the same four font sizes | T-11 |
| Merge the two scan-line painters | ~50 lines | `ScanLinePainter` + `StaticScanLinePainter` were identically named until recently | T-11 |
| Extract `RetroGlitchOverlay` / `RetroGlitchTitle` | ~140 lines | Duplicated across both effect screens | T-11 |
| `GameState` out of `build()` | — | ⚠️ Highest leverage AND highest risk. Fixes a real bug. Read `.ai/planning/roadmap.md#phase-2--foundations` first | T-06 |
| Design tokens | — | ⚠️ Check `origin/feature/movement-button` first — it already removes `flutter_screenutil` | T-10 |
| Split the god widgets | — | `start_screen.dart` 755, `game_over_screen.dart` 688 | — |
| `ScoreRepository` | — | `SharedPreferences` reached from 3 widgets; `'high_score'` is a magic string at 4 sites | T-09 |

⚠️ **Sequencing:** `origin/feature/movement-button` (head `cc95fab`) is diverged
and unmerged, and touches `flutter_screenutil` and movement controls. Resolve
T-19 before any sizing-system or controls refactor.

## Rules of engagement

- **Do not rewrite working code unnecessarily.** Minimal diffs.
- **One concern per change.** Do not mix extraction with behaviour changes.
- **Follow existing conventions** — `_buildX()` helpers, cascade setup
  (`GameState(...)..initializeGame()`), Dart 3 exhaustive `switch`.
- **Do not introduce dependencies.** No state-management package, DI container,
  or router without explicit approval — see `.ai/decisions/adr-001.md` and
  `adr-003.md`.
- **Keep the analyzer at zero.** It is currently clean; do not regress it.
- **`withValues(alpha:)`, never `withOpacity`** — the deprecated API was fully
  removed.
- If a refactor reveals a bug, **report it separately**. Do not silently fix it
  inside the refactor — that destroys the behaviour-preservation guarantee.

## Test constraints

- ⚠️ `pumpAndSettle()` NEVER settles on `StartScreen` or `GameOverScreen`
  (infinite `repeat()` animations; the latter also auto-navigates after 10 s).
  Use `pump()` with explicit durations.
- No fake exists for `audioplayers`, so `SnakeGame` cannot be pumped.
- `SharedPreferences.setMockInitialValues({})` in `setUp`.

## Deliverable

1. **Plan** — what moves where, what stays, risks, and how behaviour
   preservation is verified. Wait for approval.
2. **Characterisation tests**, if coverage is missing.
3. **The refactor** — smallest coherent commits.
4. **Proof of preservation**
   ```bash
   flutter analyze   # must be: No issues found
   flutter test      # must be: All tests passed — same count or more
   ```
   Report the before/after test count. A dropped test is a red flag unless
   deliberately consolidated.
5. **Metrics** — lines removed, duplication eliminated.
6. **Docs** — update the affected `.ai/context/*.md` and add a `### Changed`
   entry to `.ai/planning/changelog.md` (Unreleased).

## Report honestly

If behaviour changed, say exactly how and why. If a test had to be modified,
justify it. If you did not verify something, say so.
````

---

**Related:** [`implement-feature.md`](./implement-feature.md) ·
[`review.md`](./review.md) · [`../planning/roadmap.md`](../planning/roadmap.md)
