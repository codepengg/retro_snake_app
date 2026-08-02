# Business Rules

> Reverse-engineered from `lib/game/game_state.dart`, `lib/game/snake_game.dart`,
> and `lib/ui/game_over_screen.dart`. Every rule below is verified against the
> implementation and, where noted, against `test/game_state_test.dart`.

## Table of Contents

- [Rule Index](#rule-index)
- [Board & Grid](#board--grid)
- [Snake Initialization](#snake-initialization)
- [Movement](#movement)
- [Direction Input](#direction-input)
- [Collision](#collision)
- [Food & Scoring](#food--scoring)
- [Win Condition](#win-condition)
- [Pause](#pause)
- [High Score](#high-score)
- [End-of-Game Sequence](#end-of-game-sequence)
- [Audio Rules](#audio-rules)
- [Edge Cases](#edge-cases)
- [Deliberate Design Choices](#deliberate-design-choices)

---

## Rule Index

| ID | Rule | Source | Tested |
|---|---|---|---|
| BR-01 | Grid width is fixed at 20 columns | `snake_game.dart` | — |
| BR-02 | Grid height is derived from available height, clamped to 20–50 | `snake_game.dart` | — |
| BR-03 | Snake starts 3 segments long, centred, facing right | `game_state.dart` | ✅ |
| BR-04 | Tick interval is a constant 200 ms | `snake_game.dart` | — |
| BR-05 | 180° reversals are rejected | `game_state.dart` | ✅ |
| BR-06 | Input is buffered one tick | `game_state.dart` | ✅ |
| BR-07 | Wall contact ends the game | `game_state.dart` | ✅ |
| BR-08 | Body contact ends the game, tail cell included | `game_state.dart` | ✅ |
| BR-09 | Food is worth 10 points | `game_state.dart` | ✅ |
| BR-10 | Eating grows the snake by 1 (tail not removed) | `game_state.dart` | ✅ |
| BR-11 | Food never spawns on the snake | `game_state.dart` | ✅ |
| BR-12 | Filling the board is a win | `game_state.dart` | — |
| BR-13 | Only a strictly greater score is a new high score | `game_over_screen.dart` | ✅ |
| BR-14 | High score is written by `GameOverScreen` only | `game_over_screen.dart` | ✅ |
| BR-15 | Game auto-returns to menu after 10 s | `game_over_screen.dart` | — |
| BR-16 | Backgrounding pauses; resuming does not unpause | `snake_game.dart` | — |

---

## Board & Grid

**BR-01 / BR-02.** The grid is computed per layout pass in
`SnakeGame.build()`:

```dart
const int gridWidth = 20;                       // fixed
final double cellSizeW = availableWidth / gridWidth;
final double cellSizeH = availableHeight / _gridHeight;
final double cellSize = cellSizeW < cellSizeH ? cellSizeW : cellSizeH;
final int gridHeight = (availableHeight / cellSize).floor().clamp(20, 50);
```

| Property | Value |
|---|---|
| Columns | **20**, always |
| Rows | `floor(availableHeight / cellSize)`, clamped to **[20, 50]** |
| Cell size | `min(availableWidth / 20, availableHeight / previousGridHeight)` |
| Total cells | 400 – 1000 |

`availableHeight` subtracts safe-area insets, a 32.h × 2 vertical margin, an
80.h header, and a 100.h info block.

⚠️ **The grid is device-dependent**, so a score is not strictly comparable
between a short and a tall phone — a taller screen means more rows, hence more
cells and a longer possible game. There is no normalisation.

⚠️ `cellSizeH` uses `_gridHeight` (the *previous* value) to compute the *new*
`gridHeight`. This self-referential seed converges after one frame but means
the very first layout pass uses the default `_gridHeight = 30`.

## Snake Initialization

**BR-03.** `GameState.initializeGame()`:

```dart
final int safeX = (gridWidth ~/ 2).clamp(2, gridWidth - 1);
final int safeY = (gridHeight ~/ 2).clamp(0, gridHeight - 1);

_snake = [
  Position(safeX, safeY),      // head
  Position(safeX - 1, safeY),
  Position(safeX - 2, safeY),  // tail
];
```

| Rule | Value |
|---|---|
| Length | 3 segments |
| Orientation | Horizontal, head rightmost |
| Position | Board centre |
| Initial direction | `Direction.right` |
| Initial status | `GameStatus.playing` — the game starts immediately, there is no countdown |
| Initial score | 0 |

`safeX` is clamped to a minimum of 2 so the two trailing segments never receive
a negative x. The clamp replaced an `assert` that would have crashed debug
builds on narrow grids.

`initializeGame()` also rebuilds the `_occupied` set and calls `_generateFood()`.
`reset()` simply delegates to it.

## Movement

**BR-04.** One tick every 200 ms, driven by `Timer.periodic` in
`_startGameLoop()`. The interval is a compile-time constant:

```dart
static const Duration _gameDuration = Duration(milliseconds: 200);
```

**There is no difficulty progression.** The snake never speeds up, regardless
of length or score. Flagged as roadmap item 20.

Per tick, when `status == playing`:

1. Commit `_nextDirection` → `_direction`.
2. Compute `newHead` one cell in that direction.
3. Check wall collision → possibly end.
4. Check body collision → possibly end.
5. Insert `newHead` at index 0; add to `_occupied`.
6. If the new head is on the food: score, set the ate-flag, spawn new food,
   **do not** remove the tail.
7. Otherwise: remove the tail from both `_snake` and `_occupied`.

```dart
final Position newHead = switch (_direction) {
  Direction.up    => Position(head.x, head.y - 1),
  Direction.down  => Position(head.x, head.y + 1),
  Direction.left  => Position(head.x - 1, head.y),
  Direction.right => Position(head.x + 1, head.y),
};
```

`update()` returns `true` only on the tick that ends the game, and is an
immediate no-op when `status != playing`.

## Direction Input

**BR-05 / BR-06.** Two input sources feed one buffer.

| Source | Binding | Handler |
|---|---|---|
| Keyboard | `KeyboardListener` on `KeyDownEvent` | `_handleKeyboardEvent` |
| Touch | `GestureDetector.onPanEnd` | `_handleSwipe` |

**Keyboard map:**

| Key | Action |
|---|---|
| ↑ ↓ ← → | Set direction |
| Space | Toggle pause (only when `playing` or `paused`) |
| Anything else | Ignored |

**Swipe rule** — the dominant axis wins, with a 50 px/s velocity floor:

```dart
const double sensitivity = 50;
final double dx = details.velocity.pixelsPerSecond.dx;
final double dy = details.velocity.pixelsPerSecond.dy;

if (dx.abs() > dy.abs()) {
  if (dx > sensitivity)       → right
  else if (dx < -sensitivity) → left
} else {
  if (dy > sensitivity)       → down
  else if (dy < -sensitivity) → up
}
```

A swipe slower than 50 px/s in the dominant axis is discarded entirely.

**The reversal guard** compares against the *committed* direction:

```dart
void setDirection(Direction newDirection) {
  if (_isOppositeDirection(newDirection, _direction)) return;
  _nextDirection = newDirection;
}
```

This is correct and important. Comparing against `_nextDirection` instead would
allow a two-step suicide: while moving right, tap ↑ then ← within one tick, and
the snake would reverse into itself.

⚠️ **Only one input survives per tick.** `_nextDirection` is a single slot, so
a fast ↑-then-← inside one 200 ms window loses the ↑. Roadmap item 20 proposes
a short input queue.

## Collision

**BR-07 — walls.** There is no wrap-around:

```dart
if (newHead.x < 0 || newHead.x >= gridWidth ||
    newHead.y < 0 || newHead.y >= gridHeight) {
  _status = GameStatus.gameOver;
  return true;
}
```

**BR-08 — body.** O(1) via the `_occupied` mirror set:

```dart
// Self collision. Note: entering the tail cell counts as a collision even
// though it is about to be vacated. That matches the previous behaviour and
// is left unchanged deliberately — see audit note on tail-follow rules.
if (_occupied.contains(newHead)) {
  _status = GameStatus.gameOver;
  return true;
}
```

⚠️ **Deliberate divergence from classic Snake.** Most implementations allow the
head to enter the tail cell on a tick where the snake does not grow, because
that cell is vacated in the same tick. This implementation treats it as death.
The behaviour is preserved intentionally and marked in the source; changing it
is a gameplay decision, not a bug fix.

At the starting length of 3 the snake cannot reach itself, so this only matters
once the snake is 5+ segments long.

## Food & Scoring

**BR-09 / BR-10.** `+10` per food, and growth is implemented by *omitting* the
tail removal:

```dart
if (willGrow) {
  _score += 10;
  _lastAteFood = true;
  _generateFood();
} else {
  _lastAteFood = false;
  final removed = _snake.removeLast();
  _occupied.remove(removed);
}
```

Score is therefore always a multiple of 10, and
`snake.length == 3 + score / 10`.

**BR-11 — placement.** A two-strategy algorithm keyed on how full the board is:

```dart
final int freeCells = totalCells - _snake.length;
if (freeCells <= 0) { _status = GameStatus.win; return; }

// Strategy A — rejection sampling while the board is mostly empty.
if (freeCells > totalCells ~/ 4) {
  for (int attempt = 0; attempt < 50; attempt++) {
    final candidate = Position(_random.nextInt(gridWidth), _random.nextInt(gridHeight));
    if (!_occupied.contains(candidate)) { _food = candidate; return; }
  }
}

// Strategy B — pick the Nth free cell. Exact and bounded.
int target = _random.nextInt(freeCells);
for (int y = 0; y < gridHeight; y++) {
  for (int x = 0; x < gridWidth; x++) {
    final candidate = Position(x, y);
    if (_occupied.contains(candidate)) continue;
    if (target == 0) { _food = candidate; return; }
    target--;
  }
}
```

| Board state | Strategy | Guarantee |
|---|---|---|
| > 25% free | Rejection sampling, ≤ 50 attempts | Fast; falls through to B on failure |
| ≤ 25% free | Indexed scan of free cells | **Exact** — always finds a cell, uniformly |

Strategy B makes the outcome deterministic in the late game, where rejection
sampling degrades badly. The final `_status = GameStatus.win` after the loop is
unreachable while `freeCells > 0` and exists as a fail-safe.

## Win Condition

**BR-12.** The player wins when the board is completely full:

```dart
final int freeCells = totalCells - _snake.length;
if (freeCells <= 0) { _status = GameStatus.win; return; }
```

Since `_generateFood()` runs *after* the snake grows, the sequence at the end is:
one cell free → food placed there → snake eats it → `freeCells == 0` → **win**.

Reaching it requires a score of `(totalCells - 3) × 10` — between **3,970 and
9,970 points** depending on grid height. Practically unreachable, but correct.

On a win, `GameOverScreen` shows `YOU\nWIN` in gold (`AppColors.accent`)
instead of `GAME\nOVER` in red.

## Pause

Pause is a strict two-state toggle. Terminal states are unaffected:

```dart
void togglePause() {
  if (_status == GameStatus.playing)      _status = GameStatus.paused;
  else if (_status == GameStatus.paused)  _status = GameStatus.playing;
}
```

| From | To |
|---|---|
| `playing` | `paused` |
| `paused` | `playing` |
| `menu` / `gameOver` / `win` | *(unchanged)* |

Pausing also stops the background music; resuming restarts it
(`_togglePause` in `snake_game.dart`).

⚠️ There is no pause overlay — the only indication is the button label
switching between `PAUSE` and `RESUME`.

## High Score

**BR-13 / BR-14.** Strictly greater, and single-writer:

```dart
final previousBest = prefs.getInt('high_score') ?? 0;
final isNewBest = _currentScore > previousBest;   // strict >, ties do not count
if (isNewBest) await prefs.setInt('high_score', _currentScore);
```

| Condition | Persisted | ★ banner |
|---|---|---|
| `score > previousBest` | ✅ | ✅ |
| `score == previousBest` | ❌ | ❌ |
| `score < previousBest` | ❌ | ❌ |

Full rationale and the failure this rule fixes:
[local-storage.md](./local-storage.md#single-writer-rule).

⚠️ **A run abandoned via system back is never scored**, because persistence
lives on `GameOverScreen` and that screen is never reached.

## End-of-Game Sequence

**BR-15.** `_endGame()` is idempotent via `_isEnding`:

```dart
void _endGame({required bool isWin}) {
  if (_isEnding) return;
  _isEnding = true;

  _gameTimer?.cancel();
  _bgAudioPlayer.stop();

  if (!isWin) {
    _playCrashSound();
    _glitchController.repeat(reverse: true);
  }

  _glitchEffectTimer = Timer(
    Duration(seconds: isWin ? 1 : 2),
    () => _goToGameOver(isWin: isWin),
  );
}
```

| Outcome | Delay | Crash sound | Glitch animation |
|---|---|---|---|
| Death | **2 s** | ✅ | ✅ |
| Win | **1 s** | ❌ | ❌ |

The delay exists specifically so the death feedback is perceivable. An earlier
implementation navigated from a post-frame callback in `build()`, which fired
~16 ms after death and cut off both the sound and the animation.

Then on `GameOverScreen`: a 10-second countdown rendered into the button label
(`MAIN MENU (7)`) auto-returns to the menu. Tapping either action cancels it.

## Audio Rules

| Event | Player | Clip | Mode |
|---|---|---|---|
| Menu shown / resumed | `StartScreen._audioPlayer` | `start-screen-sound-effect.mp3` | `ReleaseMode.stop` |
| Gameplay | `SnakeGame._bgAudioPlayer` | `playing-sound-effect.mp3` | `ReleaseMode.loop` |
| Food eaten | `SnakeGame._audioPlayer` | `eating-sound-effect.mp3` | one-shot |
| Death | `SnakeGame._audioPlayer` | `crash-wall-sound-effect.mp3` | one-shot |

Rules:

- Background music is **guarded against restart**: `_playBackgroundMusic()`
  returns early if `state == PlayerState.playing`, and calls `resume()` rather
  than `play()` when paused.
- SFX and music use **separate `AudioPlayer` instances** so an eat sound never
  interrupts the loop.
- Every playback call is wrapped in `try/catch` — **audio failure never breaks
  gameplay**.
- ⚠️ **There is no mute control.** Music auto-plays on launch with no way to
  disable it. Highest-priority UX gap; roadmap item 14.

## Edge Cases

| Case | Behaviour | Verdict |
|---|---|---|
| Layout change mid-run (keyboard, split-screen) | `GameState` is recreated → **run resets to 0** | 🐛 Known bug, roadmap 18 |
| System back mid-run | Pops to menu; score discarded | ⚠️ By omission |
| App backgrounded mid-run | Music stops, game pauses | ✅ Correct |
| App resumed | Music resumes **only if** status is `playing`; game stays paused | ✅ Deliberate |
| Rapid double-turn within one tick | First input dropped | ⚠️ Buffer depth 1 |
| Swipe below 50 px/s | Ignored | ✅ Deliberate |
| `update()` after game over | Returns `false`, no mutation | ✅ Tested |
| `togglePause()` after game over | No-op | ✅ Tested |
| Board completely full | `GameStatus.win` | ✅ |
| Food generation exhausts 50 attempts | Falls through to exact indexed scan | ✅ |
| Very short screen (< 20 rows fit) | `clamp(20, 50)` forces 20 rows; cells may overflow the container, clipped by `ClipRect` | ⚠️ Untested |
| Audio asset missing/corrupt | Caught, logged via `debugPrint`, game continues | ✅ |
| `_endGame` called twice | Second call returns immediately | ✅ |

## Deliberate Design Choices

Choices that look like bugs but are intentional, each with a source comment.
**Do not "fix" these without a product decision.**

1. **Entering the tail cell is fatal** — diverges from classic Snake.
   `game_state.dart`.
2. **Resume does not auto-unpause** — the player may not be looking at the
   screen. `snake_game.dart`.
3. **`dispose()` is the only place an `AudioPlayer` is disposed** — lifecycle
   callbacks use `stop()` only, because disposing on background previously left
   the player unusable. `start_screen.dart`.
4. **High score is written on `GameOverScreen` only** — writing it earlier makes
   the "new best" comparison structurally impossible.
   `game_over_screen.dart`.
5. **Random geometry is generated once in `initState`, never in `build`** —
   otherwise the 1 Hz countdown `setState` reshuffles it.
   `game_over_screen.dart`, `start_screen.dart`.

---

**Related:** [state-management.md](./state-management.md) ·
[local-storage.md](./local-storage.md) · [navigation.md](./navigation.md) ·
[ui-system.md](./ui-system.md)
