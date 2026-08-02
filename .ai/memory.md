# AI Memory — Retro Snake

Concise operating context. Read this first; follow the links for depth.

---

## What this is

Offline single-player Snake game. Flutter, package `retro_snake` (⚠️ **not**
`retro_snake_app` — a wrong import broke the original test suite). ~2,650 lines
in `lib/`, version `1.2.0+6`.

**Does not exist:** networking, auth, database, DI container, push
notifications, deep links, runtime permissions, background execution,
localization, analytics, crash reporting, CI. All verified absent. Do not search
for these layers; do not add them without approval.

---

## Architecture

Layered-by-type widget app. No formal pattern — see
[adr-001](./decisions/adr-001.md).

```
lib/
├── main.dart              # MaterialApp, ThemeData, Routes
├── game/
│   ├── game_state.dart    # DOMAIN — import 'dart:math'; is the ENTIRE import list
│   ├── snake_game.dart    # loop + input + audio + lifecycle + layout
│   └── snake_painter.dart # Canvas rendering
└── ui/
    ├── app_colors.dart    # the only design-token file
    ├── start_screen.dart  # 755 lines
    ├── game_over_screen.dart # 688 lines
    └── common/retro_button.dart # the only extracted shared widget
```

**The one hard rule: `game_state.dart` must never import Flutter.** That
zero-dependency property is why 23 unit tests run without a widget tree. If you
need change notification, wrap it — `GameController extends ChangeNotifier`
owning a plain `GameState`.

Business logic lives in `GameState`. Widgets orchestrate; they do not compute
game rules.

---

## State management

`setState` + a mutable plain class. No package. See
[adr-003](./decisions/adr-003.md).

- Game loop: `Timer.periodic(200ms)` → `GameState.update()` → `setState(() {})`.
- `GameState` is **mutated in place** and is not `Listenable`.
- **Painters must snapshot values in the constructor** — reference comparison
  always reports "unchanged". Copy the `SnakePainter.shouldRepaint` pattern.
- `super(repaint: animation)` lets animations repaint without `setState`.

---

## Navigation

`Navigator` 1.0, named routes, constants in `main.dart`:

```dart
Routes.home     // '/'          StartScreen
Routes.game     // '/game'      SnakeGame
Routes.gameOver // '/game-over' GameOverScreen
```

- Never use string literals for routes.
- **Return home with `popUntil(ModalRoute.withName(Routes.home))`**, never
  `pushReplacementNamed('/')` — that stacks a second `StartScreen` and leaks its
  three controllers, timer, and audio player, once per round.
- `/game-over` takes untyped args: `{'score': int, 'isWin': bool}`. Constructor
  params `finalScore` / `isWin` are the test-friendly fallback.

---

## Persistence

One key: `high_score` (`int`) in `SharedPreferences`. That is the entire
persisted state.

⚠️ **`GameOverScreen` is the SINGLE WRITER.** `SnakeGame` used to write it too,
which made the "is this a new best?" comparison always false and the ★ NEW HIGH
SCORE ★ banner structurally unreachable. Three regression tests enforce this.
Adding a second writer breaks them — intentionally.

New-best rule is **strictly greater**; a tie does not celebrate.

---

## Conventions

| Element | Convention |
|---|---|
| Files | `snake_case.dart` |
| Classes | `UpperCamelCase`; private state `_UpperCamelCase` |
| Private members | `_leadingUnderscore` |
| Private file consts | `_kLowerCamelCase` |
| Public consts | `kLowerCamelCase` |
| Build helpers | `_buildX()` returning `Widget` |
| Object setup | Cascades — `GameState(...)..initializeGame()..setHighScore(x)` |
| Switches | Dart 3 exhaustive `switch` expressions |

Comments and doc strings are **mixed Indonesian/English**; UI copy is too. Keep
consistent with the file you are editing.

`flutter_lints`, unmodified. **Analyzer is currently at zero issues — keep it
there.**

---

## UI rules

Palette in `AppColors`. Semantics: **green = the player, purple = the
goal/record, blue = snake body & secondary actions, gold = celebration, red =
failure.**

- Colours from `AppColors`. Never a raw `Color(0x…)` in a widget.
- **Every neon element gets a matching-hue glow** (`BoxShadow` or
  `MaskFilter.blur`). This is the most consistent rule in the codebase.
- `withValues(alpha:)` — `withOpacity` was fully removed, do not reintroduce it.
- `FontWeight.normal` only; the pixel face has one weight.
- **Do not add `fontFamily` to new `TextStyle`s** — `ThemeData` provides
  `PressStart2P`.
- Scores: `value.toString().padLeft(6, '0')`.
- Interactive elements ≥ 48 px tall.
- Reserve layout space across state changes (see `_buildGameStateButton`).

⚠️ **No spacing/type/radius tokens exist**, and three sizing systems run in
parallel (`flutter_screenutil`, MediaQuery ratios, hardcoded breakpoints). Do
not add a fourth.

---

## Deliberate behaviours — do NOT "fix" these

Each has a source comment. Changing any is a product decision.

1. **Entering the tail cell is fatal**, though it is vacated that tick.
   Diverges from classic Snake.
2. **Resume does not auto-unpause** — the player may not be looking at the
   screen.
3. **`dispose()` is the sole owner of `AudioPlayer` lifetime.** Lifecycle
   callbacks call `stop()`, never `dispose()` — disposing on background
   previously left the player unusable and double-disposed it.
4. **`GameOverScreen` is the single writer of `high_score`.**
5. **Random geometry is generated once in `initState`** into a `late final`
   field, never in `build` or an `AnimatedBuilder` — the 1 Hz countdown
   `setState` would reshuffle it.
6. **`_endGame()` delays navigation 2 s (death) / 1 s (win)** so the crash
   sound and glitch animation play. Navigation must never move back into
   `build()`.

---

## Lifecycle & disposal

Order, every time:

1. Cancel `Timer`s.
2. Remove `WidgetsBindingObserver`.
3. `stop()` then `dispose()` `AnimationController`s.
4. `unawaited(player.dispose())` — `dispose()` is sync, `AudioPlayer.dispose()`
   returns a `Future`.
5. Dispose `FocusNode` / `ScrollController`.
6. `super.dispose()`.

Guard every async continuation and periodic callback on `mounted`.
Lifecycle `switch`es are exhaustive over `AppLifecycleState` (including
`hidden`) so new members become compile errors.

Audio failure must never break gameplay — every playback call is `try/catch`ed.

---

## Testing

30 tests. `flutter_test` only — **no mocking library**.

- `test/game_state_test.dart` — 23 unit tests, no widget tree needed.
- `test/widget_test.dart` — 7 widget tests.

⚠️ **`pumpAndSettle()` NEVER settles** on `StartScreen` or `GameOverScreen` —
infinite `repeat()` animations. `GameOverScreen` also runs a 10 s auto-return
countdown that navigates away mid-test. **Use `pump()` with explicit
durations.**

⚠️ **No fake exists for `audioplayers`**, so `SnakeGame` cannot be pumped. This
is the largest coverage gap. Do not fabricate a passing test for it — say the
gap out loud.

⚠️ `MaterialApp` cannot take both `home:` and a `/` route entry. Use
`onGenerateInitialRoutes` to build a real stack when testing `popUntil`.

`SharedPreferences.setMockInitialValues({})` in `setUp`.

---

## Known constraints & gotchas

| Gotcha | Detail |
|---|---|
| `GameState` created inside `build()` | Any constraint change resets the run. Known bug, task T-06 |
| Grid is device-dependent | 20 columns fixed; rows = `clamp(20, 50)` from available height. Scores are not comparable across devices |
| Input buffer depth is 1 | A fast double-turn inside one 200 ms tick loses the first input |
| 180° guard compares committed direction | Correct — comparing the buffer would allow a two-step suicide |
| Menu high score goes stale | `popUntil` does not re-run `initState`. Task T-05 |
| Back from `/game` discards the score | Persistence lives on `GameOverScreen`. Task T-07 |
| Portrait is locked in `main.dart` | Makes `StartScreen._buildLandscapeLayout()` dead code on mobile |
| ⚠️ `.env` holds a keystore password and is tracked in git | **Unremediated.** See `SECURITY_REMEDIATION.md`, task T-01 |
| ⚠️ `origin/feature/movement-button` is diverged | Removes `flutter_screenutil`. Resolve task T-19 before any sizing or controls refactor |
| Release build requests ZERO Android permissions | Preserve this |
| `package_info_plus`, `cupertino_icons` declared but never imported | Task T-14 |

**Grep false positives:** `grep -c http pubspec.yaml` returns 5 and
`grep -c dio` returns 2 — from documentation URLs and the word `au`**dio**`players`.
Likewise `hive` matches `arc`**hive**`d`. There is no networking or database.

---

## Verify before claiming done

```bash
flutter analyze   # must be: No issues found
flutter test      # must be: All tests passed
```

Report failures with the actual output. Never claim verification you did not
run.

---

## Where to look

| Question | Document |
|---|---|
| Why is it built this way? | [adr-001](./decisions/adr-001.md), [adr-002](./decisions/adr-002.md), [adr-003](./decisions/adr-003.md) |
| Architecture & data flow | [context/app-architecture.md](./context/app-architecture.md) |
| Game rules | [context/business-rules.md](./context/business-rules.md) |
| Screens & widgets | [context/ui-system.md](./context/ui-system.md), [context/components.md](./context/components.md) |
| Visual language | [context/design-principles.md](./context/design-principles.md) |
| Routing | [context/navigation.md](./context/navigation.md) |
| Storage | [context/local-storage.md](./context/local-storage.md) |
| Platform integrations | [context/platform-services.md](./context/platform-services.md) |
| Build & release | [context/release-process.md](./context/release-process.md) |
| What to work on | [planning/tasks.md](./planning/tasks.md), [planning/roadmap.md](./planning/roadmap.md) |
| Current state | [planning/implementation-progress.md](./planning/implementation-progress.md) |
| Task prompts | [prompts/](./prompts/) |
