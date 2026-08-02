# App Architecture

## Table of Contents

- [Detected Pattern](#detected-pattern)
- [Why Not the Named Patterns](#why-not-the-named-patterns)
- [Module Organization](#module-organization)
- [Layer Diagram](#layer-diagram)
- [Dependency Injection](#dependency-injection)
- [Lifecycle](#lifecycle)
- [Data Flow](#data-flow)
- [Game Loop Sequence](#game-loop-sequence)
- [Known Architectural Debt](#known-architectural-debt)

---

## Detected Pattern

**No formal architecture pattern.** The app is a **layered-by-type Flutter
widget application** with one extracted domain class.

The closest honest label is **"Model + View"**: `GameState` is the model,
`StatefulWidget`s are the views, and the views mutate the model directly. There
is no ViewModel, Presenter, Controller, Bloc, or Store between them.

| Candidate | Present? | Evidence |
|---|---|---|
| Clean Architecture | ❌ | No `domain/`, `data/`, `presentation/` split. No entities/use-cases/repositories |
| MVVM | ❌ | No ViewModel type. No observable binding — views call `setState` directly |
| MVC | ⚠️ Partial | `GameState` ≈ Model, widgets ≈ View **and** Controller merged |
| MVI | ❌ | No intents, no reducers, no immutable state objects. `GameState` is mutated in place |
| BLoC / Cubit | ❌ | `flutter_bloc` not a dependency; no `Stream`/`Sink` state plumbing |
| Redux | ❌ | No store, actions, or reducers |
| Provider / Riverpod / GetX | ❌ | None are dependencies |
| VIPER / Coordinator | ❌ | iOS-specific patterns; not applicable and not present |

**Why this is defensible here:** the app has one screen of real logic, no
network, no auth, and no shared cross-screen state beyond a single integer. The
cost of a formal pattern would exceed its benefit at 2,649 lines of `lib/`.

**Where it breaks down:** the game screen (`snake_game.dart`, 511 lines) mixes
the game loop, keyboard/gesture input, audio playback, app-lifecycle handling,
persistence, navigation, and layout in one `State` class. See
[Known Architectural Debt](#known-architectural-debt).

## Why Not the Named Patterns

The single most load-bearing fact: **`GameState` has zero Flutter dependencies.**

```dart
// lib/game/game_state.dart — the entire import list
import 'dart:math';
```

This is the one genuinely clean architectural boundary in the project. It is
what makes `test/game_state_test.dart` possible without a widget tree, and it is
the seam any future refactor should build on.

Everything on the other side of that seam is undifferentiated widget code.

## Module Organization

Organised **by technical type**, not by feature:

| Directory | Responsibility | Files |
|---|---|---|
| `lib/` | Entry point, app shell, theme, route table | `main.dart` |
| `lib/game/` | Domain logic + the game screen + rendering | 3 files, 1,033 lines |
| `lib/ui/` | Menu and game-over screens, colour tokens | 3 files, 1,459 lines |
| `lib/ui/common/` | Shared widgets | 1 file, 75 lines |

There is exactly **one** feature, so feature-first organisation would currently
add nesting without adding clarity. This is revisited in
[roadmap.md](../planning/roadmap.md) item 19.

## Layer Diagram

```mermaid
graph TD
    subgraph Entry
        M[main.dart<br/>RetroSnakeApp · ThemeData · Routes]
    end

    subgraph Screens
        SS[StartScreen<br/>755 lines]
        SG[SnakeGame<br/>511 lines]
        GO[GameOverScreen<br/>688 lines]
    end

    subgraph Domain
        GS[GameState<br/>pure Dart · no Flutter]
    end

    subgraph Rendering
        SP[SnakePainter]
        SLP[ScanLinePainter]
        SSLP[StaticScanLinePainter]
    end

    subgraph Shared
        RB[RetroButton]
        AC[AppColors]
    end

    subgraph Platform
        SPref[(SharedPreferences<br/>key: high_score)]
        AP[[audioplayers]]
    end

    M --> SS & SG & GO
    SS --> RB & SLP & SPref & AP
    SG --> GS & SP & SPref & AP
    GO --> RB & SSLP & SPref
    SP --> GS
    SS & SG & GO & RB & SP --> AC

    style GS fill:#00FF41,color:#000
    style SPref fill:#BF00FF,color:#fff
```

The green node is the only layer with a real boundary. The purple node is the
only persistence.

## Dependency Injection

**None.** There is no DI container, service locator, or constructor injection
of services. Dependencies are constructed inline at point of use:

```dart
// lib/game/snake_game.dart — initState()
_audioPlayer = AudioPlayer();
_bgAudioPlayer = AudioPlayer();

// lib/game/snake_game.dart — _loadHighScore()
final prefs = await SharedPreferences.getInstance();
```

`SharedPreferences.getInstance()` is called from **three separate files**, each
reading the same `high_score` key independently. There is no repository
abstraction over it.

**Consequence for testing:** `game_state_test.dart` needs no mocks because
`GameState` has no dependencies. `widget_test.dart` works only because
`SharedPreferences.setMockInitialValues({})` provides a platform-channel fake.
Audio has no equivalent fake, which is why no test exercises `SnakeGame`.

## Lifecycle

Both `StartScreen` and `SnakeGame` implement `WidgetsBindingObserver`.
`GameOverScreen` does not.

```mermaid
stateDiagram-v2
    [*] --> Resumed
    Resumed --> Backgrounded: paused / inactive / detached / hidden
    Backgrounded --> Resumed: resumed

    note right of Backgrounded
        StartScreen: _audioPlayer.stop()
        SnakeGame:   _bgAudioPlayer.stop()
                     + togglePause() if playing
    end note

    note right of Resumed
        StartScreen: _playStartScreenSound()
        SnakeGame:   resume music ONLY if
                     status == playing.
                     Game is NOT auto-unpaused.
    end note
```

Two deliberate rules encoded here:

1. **`dispose()` is the sole owner of `AudioPlayer` lifetime.** Backgrounding
   calls `stop()`, never `dispose()`. A comment in `start_screen.dart` records
   why: disposing on background previously left the player unusable on resume
   and double-disposed it.
2. **Resume never auto-unpauses the game.** `snake_game.dart` documents this:
   the player may not be looking at the screen yet.

## Data Flow

```mermaid
flowchart LR
    subgraph Input
        KB[Keyboard<br/>KeyboardListener]
        SW[Swipe<br/>GestureDetector.onPanEnd]
    end

    KB & SW -->|setDirection| GS[GameState._nextDirection]
    T[Timer.periodic<br/>200ms] -->|update| GS
    GS -->|mutates in place| GS
    GS -->|setState| BUILD[SnakeGame.build]
    BUILD -->|new SnakePainter<br/>with snapshot| PAINT[Canvas]
    GS -->|status transition| END[_endGame]
    END -->|pushReplacementNamed<br/>+ score + isWin| GO[GameOverScreen]
    GO -->|SharedPreferences| DISK[(high_score)]
```

Direction input is **buffered by exactly one tick**: `setDirection` writes
`_nextDirection`, and `update()` commits it to `_direction`. Two direction
changes within one 200 ms tick means the first is discarded.

The 180°-reversal guard compares against the **committed** `_direction`, not the
buffered one — which is correct, and prevents the classic "double-tap into
yourself" bug.

## Game Loop Sequence

```mermaid
sequenceDiagram
    participant T as Timer.periodic(200ms)
    participant S as _SnakeGameState
    participant G as GameState
    participant A as AudioPlayer
    participant N as Navigator

    T->>S: tick
    S->>S: guard: gameState != null && status == playing
    S->>G: update()
    G->>G: commit _nextDirection → _direction
    G->>G: compute newHead
    alt wall or self collision
        G-->>S: true (status = gameOver)
        S->>S: _endGame(isWin: false)
        S->>A: _bgAudioPlayer.stop()
        S->>A: _playCrashSound()
        S->>S: _glitchController.repeat(reverse: true)
        Note over S: 2s delay lets the death<br/>animation and sound play
        S->>N: pushReplacementNamed('/game-over', {score, isWin:false})
    else board full
        G-->>S: status = win
        S->>S: _endGame(isWin: true)
        Note over S: 1s delay
        S->>N: pushReplacementNamed('/game-over', {score, isWin:true})
    else food eaten
        G->>G: score += 10, grow, _generateFood()
        S->>A: _playEatSound()
        S->>S: setState()
    else normal move
        G->>G: insert head, remove tail
        S->>S: setState()
    end
```

`_endGame` is guarded by an `_isEnding` bool so the sequence cannot run twice.
It also cancels `_gameTimer` immediately.

## Known Architectural Debt

Ranked by impact. Full remediation plans in [roadmap.md](../planning/roadmap.md).

### 1. `GameState` is constructed inside `build()`

`snake_game.dart` creates the domain object inside `LayoutBuilder.builder`,
keyed on the computed `gridHeight`:

```dart
// TODO(retro-snake): move this out of build() — a constraint
// change mid-run currently resets the game. See audit P1-1.
if (_gameState == null || _gridWidth != gridWidth || _gridHeight != gridHeight) {
  _gameState = GameState(gridWidth: gridWidth, gridHeight: gridHeight)
    ..initializeGame()
    ..setHighScore(_highScore);
}
```

Any constraint change — keyboard, split-screen, system bar inset — silently
resets the run to score 0. This is the single highest-leverage fix in the
codebase and is tracked as roadmap item 18.

### 2. Full widget-tree rebuild at 5 Hz

The loop calls bare `setState(() {})`, rebuilding `Scaffold` → `LayoutBuilder`
→ header → buttons → help text, when only the `CustomPaint` changed. Mitigated
(not solved) by a `RepaintBoundary` around the canvas and a real
`shouldRepaint` comparison in `SnakePainter`.

### 3. Three competing sizing systems

`flutter_screenutil` (`.w/.h/.sp/.r`), manual `MediaQuery` ratio getters
(`screenWidth * 0.08`), and hardcoded doubles all coexist. See
[design-principles.md](./design-principles.md).

### 4. God widgets

`start_screen.dart` (755) and `game_over_screen.dart` (688) each hold layout,
animation, dialogs, painters, and persistence. Roughly 350 lines are duplicated
between them (dialogs, glitch overlays, scan lines).

### 5. Two near-identical scan-line painters

`ScanLinePainter` (in `start_screen.dart`, animated, takes `progress`) and
`StaticScanLinePainter` (in `game_over_screen.dart`, static). They were
identically named until recently, which is a live copy-paste hazard.

---

**Related:** [state-management.md](./state-management.md) ·
[navigation.md](./navigation.md) · [business-rules.md](./business-rules.md) ·
[adr-001](../decisions/adr-001.md) · [adr-003](../decisions/adr-003.md)
