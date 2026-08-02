# Navigation

## Table of Contents

- [Strategy](#strategy)
- [Route Table](#route-table)
- [Navigation Graph](#navigation-graph)
- [Stack Transitions](#stack-transitions)
- [Argument Passing](#argument-passing)
- [Back Button Behaviour](#back-button-behaviour)
- [Modal Navigation](#modal-navigation)
- [Auto-Return Countdown](#auto-return-countdown)
- [Not Implemented](#not-implemented)

---

## Strategy

**Imperative `Navigator` 1.0 with a static named-route table.** No router
package (`go_router`, `auto_route`, `beamer`) is used. There are no nested
navigators, no tabs, no shell routes, and no route guards.

Route names are centralised in a Dart 3 sealed-style constant holder in
`main.dart`:

```dart
abstract final class Routes {
  static const String home = '/';
  static const String game = '/game';
  static const String gameOver = '/game-over';
}
```

All navigation calls reference `Routes.*` rather than string literals.

## Route Table

| Route | Constant | Widget | Registered in |
|---|---|---|---|
| `/` | `Routes.home` | `StartScreen` | `main.dart` `routes:` |
| `/game` | `Routes.game` | `SnakeGame` | `main.dart` `routes:` |
| `/game-over` | `Routes.gameOver` | `GameOverScreen` | `main.dart` `routes:` |

`initialRoute` is `Routes.home`.

There is **no `onGenerateRoute`, no `onUnknownRoute`, and no route observer.**
An earlier `onGenerateRoute` that duplicated `/game-over` was dead code — the
`routes:` table always wins for exact-name matches — and has been removed.

## Navigation Graph

```mermaid
graph LR
    START([App launch]) --> HOME

    HOME["/  StartScreen"]
    GAME["/game  SnakeGame"]
    OVER["/game-over  GameOverScreen"]

    HOME -->|"START GAME<br/>pushNamed"| GAME
    GAME -->|"death · 2s delay<br/>pushReplacementNamed"| OVER
    GAME -->|"win · 1s delay<br/>pushReplacementNamed"| OVER
    GAME -->|"system back<br/>pop"| HOME
    OVER -->|"PLAY AGAIN<br/>pushReplacementNamed"| GAME
    OVER -->|"MAIN MENU<br/>popUntil"| HOME
    OVER -->|"10s countdown<br/>popUntil"| HOME

    HOME -.->|showDialog| D1{{HOW TO PLAY}}
    HOME -.->|showDialog| D2{{HIGH SCORES}}

    style HOME fill:#00FF41,color:#000
    style GAME fill:#00BFFF,color:#000
    style OVER fill:#FF0000,color:#fff
```

## Stack Transitions

The choice of push vs. replace vs. pop is deliberate and keeps the stack at a
constant depth of at most 2.

| Action | Call | Stack after |
|---|---|---|
| Launch | — | `[/]` |
| START GAME | `pushNamed(Routes.game)` | `[/, /game]` |
| Death or win | `pushReplacementNamed(Routes.gameOver, …)` | `[/, /game-over]` |
| PLAY AGAIN | `pushReplacementNamed(Routes.game)` | `[/, /game]` |
| MAIN MENU / countdown | `popUntil(ModalRoute.withName(Routes.home))` | `[/]` |
| System back from `/game` | default pop | `[/]` |

**Why `popUntil` and not `pushReplacementNamed('/')`:** replacing would push a
*second* `StartScreen` on top of the original, leaving the first mounted
underneath. Each orphaned instance retains three `AnimationController`s, a
repeating `Timer`, and an `AudioPlayer`. The stack — and the leak — grew by one
per round. `popUntil` returns to the already-mounted instance.

The rule is documented at the call site:

```dart
/// Returns to the already-mounted home route rather than pushing a second
/// copy of it, which previously grew the navigation stack every round.
void _goToMainMenu() {
  Navigator.of(context).popUntil(ModalRoute.withName(Routes.home));
}
```

## Argument Passing

`/game-over` accepts a `Map<String, dynamic>` via `RouteSettings.arguments`:

| Key | Type | Meaning | Default if absent |
|---|---|---|---|
| `score` | `int` | Final score for the run | `widget.finalScore` → `0` |
| `isWin` | `bool` | `true` when the board was filled | `widget.isWin` → `false` |

Sent from `snake_game.dart`:

```dart
Navigator.of(context).pushReplacementNamed(
  Routes.gameOver,
  arguments: {'score': _gameState?.score ?? 0, 'isWin': isWin},
);
```

Read in `GameOverScreen.didChangeDependencies()` — not `initState()`, because
`ModalRoute.of(context)` requires an inherited-widget lookup. A `_hasInitialized`
flag makes the read idempotent:

```dart
if (!_hasInitialized) {
  final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
  _currentScore = args?['score'] ?? widget.finalScore ?? 0;
  _isWin = args?['isWin'] ?? widget.isWin ?? false;
  _loadHighScore();
  _hasInitialized = true;
}
```

The constructor parameters `finalScore` and `isWin` exist as a fallback and are
what the widget tests use to drive the screen directly without a route.

⚠️ **Type safety gap:** arguments are an untyped `Map` with an unchecked cast. A
malformed argument map fails at runtime, not compile time.

## Back Button Behaviour

There is **no `PopScope` anywhere in the codebase.** A `GameWrapper` widget
that wrapped `/game` in a `PopScope` was removed because it was a no-op: with
the default `canPop: true`, its `onPopInvokedWithResult` callback body
(`if (!didPop) …`) could never execute.

Current behaviour:

| Screen | System back | Result |
|---|---|---|
| `/` | Exits app | Default Android behaviour |
| `/game` | Pops to `/` | Run is abandoned; score is **not** saved |
| `/game-over` | Pops to `/` | High score already persisted by then |

⚠️ Backing out of `/game` mid-run discards the score without confirmation. The
game timer is cancelled by `dispose()`, so nothing leaks — but a high score
achieved in that run is lost, because persistence happens on
`GameOverScreen`, not in the game loop. See [business-rules.md](./business-rules.md).

## Modal Navigation

Two dialogs, both raised from `StartScreen` via `showDialog` and dismissed with
`Navigator.pop(context)`:

| Dialog | Trigger | Content |
|---|---|---|
| HOW TO PLAY | `_showHowToPlayDialog()` | Swipe/keyboard instructions (Indonesian) |
| HIGH SCORES | `_showHighScoresDialog()` | The single stored high score + "More high scores coming soon!" |

Both are `AlertDialog`s styled with `AppColors.surface`. There are no bottom
sheets, snackbars, or full-screen modals anywhere in the app.

A third dialog, `_showSettingsDialog`, existed but was **unreachable dead code**
(the menu never rendered a SETTINGS button) and has been deleted. Real settings
are roadmap item 14.

## Auto-Return Countdown

`GameOverScreen` starts a 10-second `Timer.periodic` in `_setupAnimations()`
that decrements `_menuCountdown` and calls `_goToMainMenu()` at zero. The
remaining seconds are rendered into the button label:

```dart
text: _menuCountdown > 0 ? 'MAIN MENU ($_menuCountdown)' : 'MAIN MENU',
```

Tapping either action button calls `_cancelCountdown()` first. The timer is also
cancelled in `dispose()` and self-cancels if `!mounted`.

⚠️ There is no way to pause the countdown by reading the screen — only by
pressing a button. Flagged in [roadmap.md](../planning/roadmap.md).

## Not Implemented

| Feature | Status |
|---|---|
| Deep links / App Links / Universal Links | ❌ `AndroidManifest.xml` declares only `MAIN` + `LAUNCHER`; no `<data>` intent filters. No `CFBundleURLTypes` in `Info.plist` |
| Route guards / auth redirects | ❌ No authentication exists |
| Nested navigation / tabs | ❌ Single flat navigator |
| Route transition animations | ❌ Platform defaults only |
| Route observers / analytics | ❌ None |
| Restoration IDs | ❌ No state restoration |

---

**Related:** [app-architecture.md](./app-architecture.md) ·
[ui-system.md](./ui-system.md) · [business-rules.md](./business-rules.md) ·
[platform-services.md](./platform-services.md)
