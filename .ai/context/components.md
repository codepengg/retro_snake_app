# Components

> Inventory of every reusable and semi-reusable unit in `lib/`. The project has
> **one** genuinely extracted shared widget; everything else is either a private
> `_buildX()` method inside a `State` class or a `CustomPainter`.

## Table of Contents

- [Inventory](#inventory)
- [RetroButton](#retrobutton)
- [AppColors](#appcolors)
- [SnakePainter](#snakepainter)
- [ScanLinePainter](#scanlinepainter)
- [StaticScanLinePainter](#staticscanlinepainter)
- [GameState](#gamestate)
- [Position](#position)
- [Private Value Types](#private-value-types)
- [Build-Method "Components"](#build-method-components)
- [Extraction Candidates](#extraction-candidates)

---

## Inventory

| Component | File | Kind | Reusable | Used by |
|---|---|---|---|---|
| `RetroButton` | `ui/common/retro_button.dart` | `StatelessWidget` | ✅ Yes | `StartScreen`, `GameOverScreen` |
| `AppColors` | `ui/app_colors.dart` | Static token class | ✅ Yes | All 6 UI/game files |
| `SnakePainter` | `game/snake_painter.dart` | `CustomPainter` | ⚠️ Single-use | `SnakeGame` |
| `ScanLinePainter` | `ui/start_screen.dart` | `CustomPainter` | ⚠️ File-local | `StartScreen` |
| `StaticScanLinePainter` | `ui/game_over_screen.dart` | `CustomPainter` | ⚠️ File-local | `GameOverScreen` |
| `GameState` | `game/game_state.dart` | Plain Dart class | ✅ Yes | `SnakeGame`, `SnakePainter`, tests |
| `Position` | `game/game_state.dart` | Value type | ✅ Yes | `GameState`, `SnakePainter` |
| `_GlitchBar` | `ui/start_screen.dart` | Private value type | ❌ File-local | `StartScreen` |
| `Routes` | `main.dart` | Static constant holder | ✅ Yes | All navigating widgets |

---

## RetroButton

**The only extracted shared widget in the project.** `lib/ui/common/retro_button.dart`, 75 lines.

### Purpose

The neon outlined button used for every menu and action in the app. Encapsulates
the border + glow + `InkWell` ripple + responsive font sizing + minimum touch
target.

### Properties

| Property | Type | Required | Default | Notes |
|---|---|---|---|---|
| `text` | `String` | ✅ | — | Label; also used as the semantic label |
| `color` | `Color` | ✅ | — | Border, glow, ripple, and text colour |
| `onPressed` | `VoidCallback` | ✅ | — | Tap handler |
| `width` | `double?` | ❌ | `double.infinity` | Constrained to `maxWidth: 300` regardless |
| `isPrimary` | `bool` | ❌ | `false` | ⚠️ **Declared but never read** — see [issues](#issues) |

### Behaviour

```dart
final screenWidth = MediaQuery.of(context).size.width;
final isSmallScreen = screenWidth < 400;

final fontSize          = isSmallScreen ? 12.0 : 14.0;
final horizontalPadding = isSmallScreen ? 16.0 : 24.0;
final verticalPadding   = isSmallScreen ? 12.0 : 16.0;
```

| Constraint | Value |
|---|---|
| `maxWidth` | 300 |
| `minHeight` | **48** (accessibility floor) |
| `margin` | vertical 4 |
| `borderRadius` | 4 |
| Border | 2 px, `color` |
| Glow | `blurRadius: 10`, `color` @ 30% |
| Ripple | splash @ 20%, highlight @ 10% |

### Structure

```
Semantics(button: true, label: text)
└─ Container(width, constraints, margin)
   └─ Material(transparent)
      └─ InkWell(onTap, borderRadius, splash, highlight)
         └─ Container(padding, border, radius, boxShadow)
            └─ Center → FittedBox(scaleDown) → Text
```

The font family is **not** specified — it inherits `PressStart2P` from
`ThemeData.fontFamily`. This is the correct pattern; older widgets still declare
it inline redundantly.

### Example Usage

```dart
RetroButton(
  text: 'START GAME',
  color: AppColors.primary,
  onPressed: () async {
    await _audioPlayer.stop();
    if (!mounted) return;
    Navigator.pushNamed(context, Routes.game);
  },
)
```

Wrapped for the pulse emphasis used on primary actions:

```dart
AnimatedBuilder(
  animation: _pulseAnimation,
  builder: (context, child) => Transform.scale(
    scale: _pulseAnimation.value,
    child: RetroButton(text: 'PLAY AGAIN', color: AppColors.primary, onPressed: …),
  ),
)
```

### Issues

| # | Issue |
|---|---|
| 1 | `isPrimary` is accepted but never used. Callers pass it (`'isPrimary': true` in the menu map) and it has no effect — the pulse is applied externally by the caller |
| 2 | `FittedBox(scaleDown)` defeats system font scaling |
| 3 | Uses its own `screenWidth < 400` breakpoint rather than a shared token |
| 4 | No `enabled`/`loading` state — every button is always interactive |

---

## AppColors

`lib/ui/app_colors.dart`, 16 lines. A static-only class of `const Color` tokens.

Full palette and semantics: [design-principles.md](./design-principles.md#colour-palette).

```dart
AppColors.primary     // #00FF41 — the player
AppColors.secondary   // #BF00FF — the goal
AppColors.tertiary    // #00BFFF — snake body, secondary actions
AppColors.accent      // #FFD700 — celebration
AppColors.danger      // red    — failure
AppColors.background  // #0D0D0D
AppColors.surface     // #1A1A1A
AppColors.text        // white
AppColors.textDim     // white @ ~70%
```

⚠️ `text` and `textDim` are largely bypassed — most call sites write
`Colors.white.withValues(alpha: 0.4)` inline instead.

**This is the only design-token file.** There is no `AppSpacing`, `AppRadius`,
or `AppTypography` equivalent — roadmap item 12.

---

## SnakePainter

`lib/game/snake_painter.dart`, 298 lines. Renders the entire play field.

### Constructor

| Parameter | Type | Purpose |
|---|---|---|
| `gameState` | `GameState` | Source of truth for snake, food, status |
| `glitchAnimation` | `Animation<double>` | Death effect driver; also passed to `super(repaint:)` |
| `cellSize` | `double` | Pixels per grid cell |

### The snapshot pattern

`GameState` is mutated in place, so reference comparison in `shouldRepaint`
would always report "unchanged". The painter captures value fields at
construction:

```dart
SnakePainter({required this.gameState, required this.glitchAnimation, required this.cellSize})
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

**This pattern is required for any painter reading `GameState`.** Copy it.

`super(repaint: glitchAnimation)` lets the death glitch repaint without
`setState`.

### Draw pipeline

| Step | Method | Detail |
|---|---|---|
| 0 | — | `clipRect` with `inset = 4.0` |
| 1 | `_drawBackground` | Radial gradient `#0D0D0D` → `#050505` |
| 2 | `_drawGrid` | `surface` @ 15%, 0.3 px strokes |
| 3 | `_drawFood` | Circle + 12 σ glow + border + white highlight |
| 4 | `_drawSnake` | Delegates per segment |
| 5 | `_drawGlitchEffect` | Only when `status == gameOver`; `Random(42)` fixed seed |

`_drawSnakeHead` adds two eyes in `AppColors.background`. `_drawSnakeBody`
fades opacity `1.0 → 0.5` toward the tail:

```dart
final double opacity = 1.0 - (index / totalLength * 0.5);
```

Segments are drawn at 90% of `cellSize`, centred, so cells read as distinct.

### Usage

```dart
RepaintBoundary(
  child: CustomPaint(
    size: Size(gameWidth, gameHeight),
    painter: SnakePainter(
      gameState: _gameState!,
      glitchAnimation: _glitchAnimation,
      cellSize: cellSize,
    ),
  ),
)
```

The `RepaintBoundary` is required — without it the canvas shares a layer with
the rest of the screen.

---

## ScanLinePainter

`lib/ui/start_screen.dart`. Animated CRT background for the menu.

| Property | Type | Purpose |
|---|---|---|
| `progress` | `double` | Sweep position, `-0.1 → 1.1` |

Draws one moving line (`primary` @ 10%, 2 px) plus static lines every 4 px
(white @ 2%).

```dart
@override
bool shouldRepaint(covariant ScanLinePainter oldDelegate) =>
    oldDelegate.progress != progress;
```

⚠️ **Performance note:** the static-line `Paint` is hoisted out of the loop. It
was previously allocated *per line* — roughly 200 allocations per frame, at
60 fps, forever, on an idle menu screen.

---

## StaticScanLinePainter

`lib/ui/game_over_screen.dart`. Static scan lines every 3 px, white @ 3%.
No parameters. `shouldRepaint => false`.

⚠️ This and `ScanLinePainter` are near-duplicates in separate files and **shared
the same class name until recently**. Merging them into
`lib/ui/common/retro_scanlines.dart` is roadmap item 13.

---

## GameState

`lib/game/game_state.dart`, 224 lines. The domain model — full API and rules in
[state-management.md](./state-management.md#gamestate--the-domain-model) and
[business-rules.md](./business-rules.md).

**Its entire import list is `dart:math`.** No Flutter, no plugins, no I/O. This
is the only clean architectural boundary in the project and the reason 30 unit
tests run without a widget tree. **Do not add Flutter imports to this file.**

```dart
final state = GameState(gridWidth: 20, gridHeight: 30)
  ..initializeGame()
  ..setHighScore(previousBest);
```

---

## Position

`lib/game/game_state.dart`. Immutable grid coordinate.

```dart
class Position {
  final int x;
  final int y;
  const Position(this.x, this.y);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Position && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Position($x, $y)';
}
```

Value equality plus `Object.hash` is what makes `Set<Position>` membership
checks valid — the basis of the O(1) collision test. Two unit tests lock this
in.

---

## Private Value Types

### `_GlitchBar` — `lib/ui/start_screen.dart`

Precomputed geometry for one glitch bar, generated once in `initState`:

| Field | Type |
|---|---|
| `leftFactor` / `topFactor` | `double` (0–1, multiplied by screen size at paint time) |
| `width` / `height` | `double` |
| `color` | `Color` |

Exists specifically so the overlay does not call `Random()` or
`DateTime.now()` inside `build`. See
[design-principles.md](./design-principles.md#animation).

### `_kMotivationalTexts` / `_kGlitchColors`

File-private `const List`s in `game_over_screen.dart` and `start_screen.dart`.

---

## Build-Method "Components"

Most UI is decomposed into private `_buildX()` methods rather than widgets.
**These do not get their own element, so they rebuild with their parent.**

| Method | File | Would extract to |
|---|---|---|
| `_buildGlitchTitle` / `_buildTitleText` | both effect screens | `RetroGlitchTitle` |
| `_buildGlitchOverlay` | both effect screens | `RetroGlitchOverlay` |
| `_buildScanLineEffect` / `_buildScanLines` | both effect screens | `RetroScanlines` |
| `_showHowToPlayDialog` / `_showHighScoresDialog` | `start_screen.dart` | `RetroDialog` |
| `_buildScoreDisplay` | `game_over_screen.dart` | `ScoreCard` |
| `_buildHeader` / `_buildScoreColumn` | `snake_game.dart` | `ScoreHeader` |
| `_buildGameStateButton` | `snake_game.dart` | `GameStatusButton` |
| `_buildMenuButtons` | `start_screen.dart` | `RetroMenu` |

`_buildScoreColumn` is the best-factored of these — it already takes typed
parameters and returns a `Semantics`-wrapped subtree, so it is a drop-in
extraction.

---

## Extraction Candidates

Ranked by duplicated lines removed. Roadmap item 13.

| Priority | Component | Removes | Sources |
|---|---|---|---|
| 1 | `RetroDialog` | ~250 lines | Two dialogs re-deriving four font sizes each |
| 2 | `RetroGlitchOverlay` | ~60 lines | Duplicated in both effect screens |
| 3 | `RetroScanlines` | ~50 lines | Merges the two painters |
| 4 | `RetroGlitchTitle` | ~80 lines | RGB-split title logic duplicated |
| 5 | `ScoreCard` | ~75 lines | Reusable on both game and game-over screens |
| 6 | `AppSpacing` / `AppRadius` / `AppTypography` | — | No equivalent exists (item 12) |

**Suggested target structure:**

```
lib/ui/common/
├── retro_button.dart        ← exists
├── retro_dialog.dart        ← new
├── retro_scanlines.dart     ← new (merges both painters)
├── retro_glitch_overlay.dart← new
├── retro_glitch_title.dart  ← new
└── score_card.dart          ← new

lib/ui/theme/
├── app_colors.dart          ← move
├── app_spacing.dart         ← new
├── app_radius.dart          ← new
└── app_typography.dart      ← new
```

---

**Related:** [ui-system.md](./ui-system.md) ·
[design-principles.md](./design-principles.md) ·
[state-management.md](./state-management.md) · [roadmap.md](../planning/roadmap.md)
