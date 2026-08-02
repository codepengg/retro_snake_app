# Prompt — Bug Fix

Reusable prompt for debugging Retro Snake with root-cause analysis.

---

## Table of Contents

- [Usage](#usage)
- [Prompt](#prompt)

---

## Usage

Copy the block below, fill in `{{BUG}}`, and paste.

---

## Prompt

````markdown
You are a Senior Flutter Engineer debugging **Retro Snake**, an offline
single-player arcade game (package `retro_snake`).

## Reported bug

{{BUG}}

## Method — root cause, not symptom

1. **Reproduce.** Identify the exact conditions. If you cannot reproduce it,
   say so before proposing a fix.
2. **Read the actual code.** Do not infer from names.
3. **Trace to the root cause.** Explain the causal chain, not just the
   misbehaving line.
4. **Check the known-issues lists first** (below) — the bug may already be
   catalogued with an analysis.
5. **Check whether it is deliberate** (see the list below) — several behaviours
   look like bugs and are not.
6. **Propose the minimal fix.** Then wait for approval.
7. **Write a failing test first**, if the bug is testable.

## Check these before assuming a new bug

**Already-catalogued issues** — see `.ai/planning/implementation-progress.md#known-broken-or-missing`
and `.ai/planning/tasks.md`:

| Symptom | Root cause | Task |
|---|---|---|
| Score resets mid-game | `GameState` constructed inside `LayoutBuilder.builder`; any constraint change recreates it | T-06 |
| Menu shows an old high score | `popUntil` returns to the existing `StartScreen`; `initState` does not re-run | T-05 |
| Score lost on system back from `/game` | Persistence lives on `GameOverScreen`, which is never reached | T-07 |
| Text too small / ignores system font size | ~15 `FittedBox(scaleDown)` wrappers defeat scaling; some sizes are 6 px | T-12 |
| Music cannot be turned off | No mute control exists anywhere | T-04 |

**Deliberate behaviours — do NOT "fix" without a product decision.** Each has a
source comment explaining why:

1. Entering the tail cell is fatal, even though it is vacated that tick
   (`game_state.dart`).
2. Resume does not auto-unpause — the player may not be looking
   (`snake_game.dart`).
3. `dispose()` is the only place an `AudioPlayer` is disposed; lifecycle
   callbacks use `stop()` (`start_screen.dart`).
4. `GameOverScreen` is the single writer of `high_score`
   (`game_over_screen.dart`).
5. Random geometry is computed in `initState`, never `build`
   (`game_over_screen.dart`, `start_screen.dart`).
6. `_buildGameStateButton` returns a fixed-height `SizedBox` in terminal states
   so the layout does not jump; navigation is driven by `_endGame()`, not
   `build()`.

## High-suspicion areas

Ranked by how often they have actually produced bugs here:

| Area | What to check |
|---|---|
| `build()` side effects | `GameState` is created in `LayoutBuilder`. Anything else that mutates or navigates from `build` is a bug |
| Widget lifetime | `mounted` guards on every async continuation and timer callback |
| `AudioPlayer` state | Disposed-then-reused, or double-disposed |
| Timer cancellation | `_gameTimer`, `_glitchEffectTimer`, `_glitchTimer`, `_menuCountdownTimer` |
| Navigation stack | `pushReplacementNamed('/')` instead of `popUntil` stacks screens and leaks |
| `shouldRepaint` | `GameState` is mutated in place, so reference comparison always says "unchanged". `SnakePainter` snapshots values in its constructor — copy that pattern |
| Randomness in build | Causes visible flicker under any repeated `setState` |
| Route arguments | Untyped `Map<String, dynamic>` with unchecked casts |
| One-tick input buffer | `_nextDirection` holds ONE input; a fast double-turn inside 200 ms loses the first |

## Test constraints you must respect

- ⚠️ `pumpAndSettle()` NEVER settles on `StartScreen` or `GameOverScreen` —
  both run infinite `repeat()` animations. `GameOverScreen` additionally runs a
  10 s countdown that navigates away. Use `pump()` with explicit durations.
- `SharedPreferences.setMockInitialValues({})` in `setUp`.
- No fake exists for `audioplayers`, so `SnakeGame` cannot be pumped in a
  widget test. If the bug is in `SnakeGame`, say the test gap out loud rather
  than inventing a passing test.
- Domain bugs belong in `test/game_state_test.dart` — no widget tree needed.

## Deliverable

1. **Root cause** — the causal chain, with `file:line` references.
2. **Reproduction** — exact steps or the failing test.
3. **Fix** — minimal. Do not refactor surrounding code opportunistically.
4. **Regression test** — failing before, passing after.
5. **Verification**
   ```bash
   flutter analyze   # must be: No issues found
   flutter test      # must be: All tests passed
   ```
6. **Docs** — if the fix changes documented behaviour, update the relevant
   `.ai/context/*.md` and add a `### Fixed` entry to
   `.ai/planning/changelog.md` (Unreleased).

## Report honestly

If you cannot reproduce it, say so. If the fix is a guess, label it a guess. If
tests fail, paste the output. Never claim verification you did not run.
````

---

**Related:** [`review.md`](./review.md) · [`generate-tests.md`](./generate-tests.md) ·
[`../planning/tasks.md`](../planning/tasks.md)
