# Local Storage

## Table of Contents

- [Summary](#summary)
- [The Complete Schema](#the-complete-schema)
- [Access Sites](#access-sites)
- [Read/Write Lifecycle](#readwrite-lifecycle)
- [Single-Writer Rule](#single-writer-rule)
- [Caching Strategy](#caching-strategy)
- [Migrations](#migrations)
- [Platform Storage Locations](#platform-storage-locations)
- [Not Implemented](#not-implemented)
- [Known Issues](#known-issues)

---

## Summary

The app persists **exactly one integer**.

| Technology | Present | Notes |
|---|---|---|
| `shared_preferences` | ✅ | The only persistence in the app |
| SQLite / `sqflite` / Drift | ❌ | Not a dependency |
| Hive / Isar / ObjectBox | ❌ | Not a dependency |
| Room / Core Data | ❌ | No native persistence code |
| `flutter_secure_storage` / Keychain / Keystore | ❌ | Not a dependency |
| File I/O (`dart:io`, `path_provider`) | ❌ | `path_provider` is a transitive dep only; never imported in `lib/` |

There is no cache, no sync engine, and no offline queue — the app is offline by
construction, so there is nothing to synchronise.

## The Complete Schema

| Key | Type | Default | Written by | Read by |
|---|---|---|---|---|
| `high_score` | `int` | `0` | `GameOverScreen` **only** | `StartScreen`, `SnakeGame`, `GameOverScreen` |

That is the entire persisted state of the application. There is no settings
store, no mute flag, no difficulty preference, and no session data.

The key is a bare string literal repeated at four call sites — there is no
constants file for it:

```
lib/ui/game_over_screen.dart:207   prefs.getInt('high_score') ?? 0
lib/ui/game_over_screen.dart:211   prefs.setInt('high_score', _currentScore)
lib/ui/start_screen.dart:194       prefs.getInt('high_score') ?? 0
lib/game/snake_game.dart:120       prefs.getInt('high_score') ?? 0
```

## Access Sites

`SharedPreferences.getInstance()` is called directly inside widget `State`
classes. There is **no repository, DAO, or service abstraction**, and no
dependency injection — see
[app-architecture.md](./app-architecture.md#dependency-injection).

### `StartScreen._loadHighScore()` — display only

```dart
Future<void> _loadHighScore() async {
  final prefs = await SharedPreferences.getInstance();
  final highScore = prefs.getInt('high_score') ?? 0;
  if (mounted) {
    setState(() => _highScore = highScore);
  }
}
```

Called from `initState`. The value is rendered only when `> 0`, so a fresh
install shows no high-score line at all.

### `SnakeGame._loadHighScore()` — display + injection

```dart
Future<void> _loadHighScore() async {
  final prefs = await SharedPreferences.getInstance();
  final highScore = prefs.getInt('high_score') ?? 0;
  if (!mounted) return;
  setState(() {
    _highScore = highScore;
    // May be null on the first frame; [build] applies it on creation.
    _gameState?.setHighScore(highScore);
  });
}
```

⚠️ **Ordering subtlety:** `_loadHighScore()` is started in `initState`, but
`_gameState` is not created until the first `build()`. The `?.` is therefore
usually a no-op — the real injection happens in `build()`:

```dart
_gameState = GameState(gridWidth: gridWidth, gridHeight: gridHeight)
  ..initializeGame()
  ..setHighScore(_highScore);
```

`SnakeGame` **never writes** the key.

### `GameOverScreen._loadHighScore()` — the only writer

```dart
Future<void> _loadHighScore() async {
  final prefs = await SharedPreferences.getInstance();
  final previousBest = prefs.getInt('high_score') ?? 0;
  final isNewBest = _currentScore > previousBest;

  if (isNewBest) {
    await prefs.setInt('high_score', _currentScore);
  }

  if (!mounted) return;
  setState(() {
    _isNewHighScore = isNewBest;
    _highScore = isNewBest ? _currentScore : previousBest;
  });
}
```

Triggered from `didChangeDependencies()` once, guarded by `_hasInitialized`.

## Read/Write Lifecycle

```mermaid
sequenceDiagram
    autonumber
    participant U as User
    participant SS as StartScreen
    participant SG as SnakeGame
    participant GO as GameOverScreen
    participant P as SharedPreferences

    U->>SS: launch
    SS->>P: getInt('high_score')
    P-->>SS: previous best (or 0)
    Note over SS: shown only if > 0

    U->>SG: START GAME
    SG->>P: getInt('high_score')
    P-->>SG: previous best
    Note over SG: header display only — never writes

    SG->>GO: death/win + {score, isWin}
    GO->>P: getInt('high_score')
    P-->>GO: previousBest
    GO->>GO: isNewBest = score > previousBest

    alt new best
        GO->>P: setInt('high_score', score)
        GO->>GO: show ★ NEW HIGH SCORE! ★
    else not a best
        Note over GO: banner suppressed
    end

    U->>SS: MAIN MENU (popUntil)
    Note over SS: ⚠️ StartScreen is NOT re-mounted,<br/>so _highScore is stale until relaunch
```

## Single-Writer Rule

**`GameOverScreen` is the only writer of `high_score`.** This is a hard
invariant with a recorded rationale in the source:

```dart
/// This screen is the single owner of the `high_score` key. The game screen
/// used to write it too, which meant the comparison here always saw the
/// already-updated value and [_isNewHighScore] could never be true.
```

`SnakeGame` had a `_saveHighScore()` that ran before navigation. By the time
`GameOverScreen` read the key back to decide whether the run was a personal
best, the value had already been raised — so `_currentScore > savedHighScore`
was always `false` and the ★ NEW HIGH SCORE ★ banner was structurally
unreachable.

Two regression tests lock this in (`test/widget_test.dart`):

- *"celebrates a score that beats the stored best"*
- *"does not celebrate a score below the stored best"*
- *"persists a new best to SharedPreferences"*

**If you add score persistence anywhere else, these tests will fail — that is
intended.**

## Caching Strategy

None, in the HTTP/data sense. `shared_preferences` maintains its own in-memory
cache after the first `getInstance()`, so repeated reads do not hit disk.

`SharedPreferences.getInstance()` is called fresh at each site rather than
being held in a field; the plugin returns the same singleton instance, so this
is cheap but reads as accidental rather than deliberate.

## Migrations

**None, and none are needed** — a single `int` key with a `?? 0` fallback is
forward- and backward-compatible by construction. Any future schema change
(e.g. a top-10 leaderboard list) will need a migration path where none exists
today.

## Platform Storage Locations

Managed entirely by the `shared_preferences` plugin:

| Platform | Backing store |
|---|---|
| Android | `SharedPreferences` XML in app-private storage |
| iOS / macOS | `NSUserDefaults` |
| Web | `window.localStorage` |
| Linux / Windows | JSON file in the app support directory |

Data is **unencrypted** on every platform. This is acceptable — a high score is
not sensitive — but note that it is also **trivially user-editable** on a rooted
or jailbroken device. There is no server-side validation because there is no
server.

## Not Implemented

| Capability | Status |
|---|---|
| Settings persistence (mute, difficulty) | ❌ Roadmap item 14. The removed settings dialog showed hardcoded text, not stored values |
| Multiple high scores / leaderboard | ❌ The HIGH SCORES dialog renders one entry plus *"More high scores coming soon!"* |
| Player name / profile | ❌ |
| Game-state save/resume | ❌ Backgrounding pauses; killing the app loses the run |
| Encrypted storage | ❌ Nothing sensitive is stored |
| Backup/restore rules | ❌ No `android:allowBackup` override; platform defaults apply |

## Known Issues

| # | Issue | Severity |
|---|---|---|
| 1 | `'high_score'` is a magic string repeated at 4 sites — no constant | Low |
| 2 | No repository abstraction; `SharedPreferences` reached directly from 3 widgets | Medium |
| 3 | `StartScreen._highScore` goes stale after `popUntil` (screen not re-mounted, `initState` does not re-run) | **Medium — user-visible** |
| 4 | Abandoning a run via system back never persists the score | Medium |
| 5 | `SnakeGame`'s `_loadHighScore` races the first `build()`; correctness depends on the `build()` fallback | Low |

**Issue 3 in detail:** `_goToMainMenu()` uses `popUntil`, which returns to the
*existing* `StartScreen` instance rather than creating a new one. `initState`
does not re-run, so `_loadHighScore()` is not called again and the menu keeps
showing the pre-game value until the app is relaunched. A `RouteObserver` or a
`didPopNext` hook would fix it.

---

**Related:** [state-management.md](./state-management.md) ·
[business-rules.md](./business-rules.md) · [navigation.md](./navigation.md) ·
[networking.md](./networking.md)
