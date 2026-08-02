# State Management

## Table of Contents

- [Solution](#solution)
- [State Inventory](#state-inventory)
- [GameState — the domain model](#gamestate--the-domain-model)
- [Propagation Model](#propagation-model)
- [Cross-Screen State](#cross-screen-state)
- [Animation State](#animation-state)
- [Timers](#timers)
- [Disposal Contract](#disposal-contract)
- [Known Issues](#known-issues)

---

## Solution

**`setState` + a plain mutable Dart class.** No state-management package is
installed — see [project-context.md](./project-context.md#dependencies).

| Mechanism | Used for |
|---|---|
| `GameState` (plain class, mutated in place) | Snake, food, score, direction, status |
| `State` fields + `setState` | Screen-local UI state |
| `AnimationController` | Glitch, pulse, scan-line, fade effects |
| `Timer` / `Timer.periodic` | Game loop, glitch cadence, countdown |
| `SharedPreferences` | The one cross-screen value (`high_score`) |

Rationale and alternatives considered: [adr-003](../decisions/adr-003.md).

## State Inventory

### `GameState` — `lib/game/game_state.dart`

| Field | Type | Exposed via | Notes |
|---|---|---|---|
| `_snake` | `List<Position>` | `snake` → `List.unmodifiable` | Index 0 is the head |
| `_occupied` | `Set<Position>` | *(private)* | Mirror of `_snake` for O(1) lookups |
| `_food` | `Position` | `food` | |
| `_direction` | `Direction` | `direction` | Committed direction |
| `_nextDirection` | `Direction` | *(private)* | Buffered input, committed on `update()` |
| `_status` | `GameStatus` | `status` | `menu · playing · paused · gameOver · win` |
| `_score` | `int` | `score` | +10 per food |
| `_highScore` | `int` | `highScore` | Injected via `setHighScore` — **not** loaded by the class itself |
| `_lastAteFood` | `bool` | `consumeAteFoodFlag()` | One-shot flag, read-and-clear |

### `_SnakeGameState` — `lib/game/snake_game.dart`

| Field | Purpose |
|---|---|
| `_gameState` | Nullable; created in `build()` (see [known issues](#known-issues)) |
| `_gridWidth` / `_gridHeight` | Last computed grid; used to detect layout changes |
| `_highScore` | Loaded from prefs, injected into `GameState` on creation |
| `_isEnding` | Re-entrancy guard so `_endGame` runs once |
| `_gameTimer` | The 200 ms loop |
| `_glitchEffectTimer` | Delays navigation so the death animation plays |
| `_glitchController` / `_glitchAnimation` | Death effect |
| `_audioPlayer` / `_bgAudioPlayer` | SFX and looping music, separate players |
| `_focusNode` | Keyboard capture |

### `_StartScreenState` — `lib/ui/start_screen.dart`

| Field | Purpose |
|---|---|
| `_highScore` | Displayed only if `> 0` |
| `_glitchController` / `_pulseController` / `_scanLineController` | CRT effects |
| `_titleJitter` / `_glitchBars` | **Precomputed once in `initState`** — see [known issues](#known-issues) |
| `_glitchTimer` | Fires a glitch every 4 s with 70% probability |
| `_audioPlayer`, `_scrollController` | |

### `_GameOverScreenState` — `lib/ui/game_over_screen.dart`

| Field | Purpose |
|---|---|
| `_currentScore` / `_highScore` | From route args / prefs |
| `_isNewHighScore` | Drives the ★ banner |
| `_isWin` | Switches title to `YOU\nWIN` and the colour to gold |
| `_hasInitialized` | Makes the `didChangeDependencies` read idempotent |
| `_motivationalText` / `_titleJitter` | **Precomputed once** |
| `_menuCountdown` / `_menuCountdownTimer` | 10 s auto-return |
| `_fadeController` / `_glitchController` / `_pulseController` | |

## GameState — the domain model

The only class with a real boundary: **its entire import list is `dart:math`.**
No Flutter, no plugins, no I/O. This is what makes 30 unit tests possible
without a widget tree.

Public surface:

```dart
GameState({required int gridWidth, required int gridHeight})

// Commands
void initializeGame()
void reset()                      // delegates to initializeGame()
void setDirection(Direction d)    // rejects 180° reversals
void setStatus(GameStatus s)
void setHighScore(int score)
void togglePause()
bool update()                     // returns true if this tick ended the game
bool consumeAteFoodFlag()         // read-and-clear

// Queries
List<Position> get snake          // unmodifiable
Position get food
Direction get direction
GameStatus get status
int get score
int get highScore
```

`Position` is a value type with `operator ==` and `Object.hash`-based
`hashCode`, which is what allows `Set<Position>` membership checks.

⚠️ **`GameState` is mutated in place and emits no change notifications.** It is
not `Listenable`. Callers must poll it and call `setState` themselves. This is
the root of the rebuild inefficiency described below.

## Propagation Model

```mermaid
flowchart TD
    subgraph Inputs
        K[KeyboardListener<br/>arrows · space]
        G[GestureDetector<br/>onPanEnd swipe]
    end

    K -->|setDirection| NEXT[_nextDirection]
    G -->|setDirection| NEXT

    TIMER[Timer.periodic 200ms] -->|update| COMMIT[_direction = _nextDirection]
    NEXT --> COMMIT
    COMMIT --> MUTATE[mutate _snake / _food / _score / _status]
    MUTATE --> SETSTATE["setState(() {})"]
    SETSTATE --> REBUILD[full SnakeGame subtree rebuilds]
    REBUILD --> NEWPAINTER[new SnakePainter with value snapshot]
    NEWPAINTER --> SHOULD{shouldRepaint?}
    SHOULD -->|head/length/food/status/cellSize changed| CANVAS[repaint canvas]
    SHOULD -->|unchanged| SKIP[skip]

    style SETSTATE fill:#FFD700,color:#000
```

**Input is buffered by exactly one tick.** `setDirection` only writes
`_nextDirection`; `update()` commits it. Two direction changes inside one 200 ms
window means the first is silently dropped.

The reversal guard compares the candidate against the **committed** `_direction`,
not the buffer — which correctly prevents the "tap up then left while moving
right" self-kill.

### Painter repaint contract

`SnakePainter` cannot compare `GameState` by reference (it is mutated in place),
so it snapshots value fields at construction:

```dart
SnakePainter({required this.gameState, ...})
    : _head = gameState.snake.isEmpty ? null : gameState.snake.first,
      _snakeLength = gameState.snake.length,
      _foodPosition = gameState.food,
      _status = gameState.status,
      super(repaint: glitchAnimation);

@override
bool shouldRepaint(covariant SnakePainter oldDelegate) =>
    oldDelegate._head != _head ||
    oldDelegate._snakeLength != _snakeLength ||
    oldDelegate._foodPosition != _foodPosition ||
    oldDelegate._status != _status ||
    oldDelegate.cellSize != cellSize;
```

`super(repaint: glitchAnimation)` lets the death glitch drive repaints directly
from the `Animation`, bypassing `setState` entirely.

## Cross-Screen State

There is **no in-memory shared state**. The only value crossing a screen
boundary is persisted:

```mermaid
sequenceDiagram
    participant SS as StartScreen
    participant SG as SnakeGame
    participant GO as GameOverScreen
    participant P as SharedPreferences

    SS->>P: getInt('high_score')  [display only]
    SG->>P: getInt('high_score')  [display in header]
    Note over SG: SnakeGame NEVER writes.
    SG->>GO: route args {score, isWin}
    GO->>P: getInt('high_score')  [previous best]
    GO->>GO: isNewBest = score > previousBest
    alt isNewBest
        GO->>P: setInt('high_score', score)
    end
```

**Single-writer rule.** `GameOverScreen` is the *only* writer of `high_score`.
This is load-bearing and documented in the source:

```dart
/// This screen is the single owner of the `high_score` key. The game screen
/// used to write it too, which meant the comparison here always saw the
/// already-updated value and [_isNewHighScore] could never be true.
```

Consequence: **abandoning a run via system back never persists the score**,
because `GameOverScreen` is never reached. See
[navigation.md](./navigation.md#back-button-behaviour).

## Animation State

| Controller | Screen | Duration | Mode |
|---|---|---|---|
| `_glitchController` | Start | 150 ms | Forward/reverse on a 4 s probabilistic timer |
| `_pulseController` | Start | 2 s | `repeat(reverse: true)` — **infinite** |
| `_scanLineController` | Start | 3 s | `repeat()` — **infinite** |
| `_glitchController` | Game | 100 ms | `repeat(reverse: true)` during death only |
| `_fadeController` | Game Over | 1500 ms | One-shot `forward()` |
| `_glitchController` | Game Over | 100 ms | Forward/reverse on a 3 s timer |
| `_pulseController` | Game Over | 2 s | `repeat(reverse: true)` — **infinite** |

⚠️ **Testing implication:** the infinite controllers mean `pumpAndSettle()`
never settles on `StartScreen` or `GameOverScreen`. All widget tests must use
`pump()` with explicit durations. This is why `widget_test.dart` uses
`await tester.pump()` twice rather than `pumpAndSettle`.

### Randomness must not live in `build()`

Both effect screens previously called `Random()` (and `DateTime.now()`) inside
build methods and `AnimatedBuilder` callbacks. Because `GameOverScreen`'s
countdown calls `setState` once per second, the motivational message reshuffled
every second for ten seconds.

The convention now is: **generate random geometry once in `initState`, store it
in a `late final` field.**

```dart
/// Fixed jitter/glitch geometry, generated once. Previously these were
/// re-randomised inside build via `Random()` and `DateTime.now()`, which ran
/// on every animation frame.
late final Offset _titleJitter;
late final List<_GlitchBar> _glitchBars;
```

There is a regression test for this: *"keeps the same motivational message
across rebuilds"* in `test/widget_test.dart`.

## Timers

| Timer | Location | Period | Cancelled by |
|---|---|---|---|
| `_gameTimer` | `SnakeGame` | 200 ms | `dispose()`, `_endGame()` |
| `_glitchEffectTimer` | `SnakeGame` | one-shot 1–2 s | `dispose()` |
| `_glitchTimer` | `StartScreen` | 4 s | `dispose()` |
| `_glitchTimer` | `GameOverScreen` | 3 s | `dispose()`, self on `!mounted` |
| `_menuCountdownTimer` | `GameOverScreen` | 1 s | `dispose()`, `_cancelCountdown()`, self at 0 |

Every periodic callback guards on `mounted` before touching state.

## Disposal Contract

Rules the codebase follows, in order:

1. Cancel all `Timer`s **first**.
2. Remove the `WidgetsBindingObserver`.
3. `stop()` then `dispose()` `AnimationController`s.
4. `unawaited(player.dispose())` for audio — `dispose()` is synchronous but
   `AudioPlayer.dispose()` returns a `Future`.
5. Dispose `FocusNode` / `ScrollController`.
6. `super.dispose()` last.

**`dispose()` is the sole owner of `AudioPlayer` lifetime.** Lifecycle callbacks
may call `stop()` but never `dispose()`.

## Known Issues

| # | Issue | Impact | Roadmap |
|---|---|---|---|
| 1 | `GameState` constructed inside `LayoutBuilder.builder` — any constraint change resets the run | **High** | Item 18 |
| 2 | Bare `setState(() {})` at 5 Hz rebuilds the whole subtree | Medium | Item 18 |
| 3 | `GameState` is not `Listenable`, so views must poll | Medium | Item 18 |
| 4 | `high_score` read from three files with no repository abstraction | Medium | Item 14 |
| 5 | Route arguments are an untyped `Map` with unchecked casts | Low | Item 16 |
| 6 | One-tick input buffer drops rapid double-turns | Low | Item 20 |

---

**Related:** [app-architecture.md](./app-architecture.md) ·
[local-storage.md](./local-storage.md) · [business-rules.md](./business-rules.md) ·
[adr-003](../decisions/adr-003.md)
