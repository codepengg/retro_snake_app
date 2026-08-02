# Prompt — Generate Tests

Reusable prompt for writing tests in Retro Snake using its actual testing setup.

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
You are a Senior Flutter Engineer writing tests for **Retro Snake** (package
`retro_snake`).

## Test target

{{TARGET}}

## Current setup — read before writing

| Fact | Value |
|---|---|
| Framework | `flutter_test` (SDK). **No `mockito`, `mocktail`, or `bloc_test`** |
| Existing tests | 30, all passing |
| Unit tests | `test/game_state_test.dart` — 23 |
| Widget tests | `test/widget_test.dart` — 7 |
| Integration tests | ❌ No `integration_test/` directory |
| Golden tests | ❌ None |
| Coverage tooling | ❌ Not configured |
| Package name | `retro_snake` — **not** `retro_snake_app`. A wrong import here is what made the original suite fail to compile |

## Non-negotiable test constraints

These are properties of this codebase, not preferences. Violating them produces
tests that hang or pass falsely.

### 1. `pumpAndSettle()` NEVER settles on `StartScreen` or `GameOverScreen`

Both run infinite `repeat()` animations (pulse 2 s, scan line 3 s), so the
frame scheduler never idles. **`GameOverScreen` additionally runs a 10-second
auto-return countdown that navigates the screen away**, so `pumpAndSettle` will
time out *and* destroy the widget you were about to assert on.

```dart
// ❌ Times out, then asserts against an unmounted screen
await tester.pumpAndSettle();

// ✅ Explicit frames
await tester.pump();
await tester.pump();

// ✅ Explicit duration when an animation must advance
await tester.pump(const Duration(milliseconds: 300));
```

### 2. `SharedPreferences` needs a mock

```dart
setUp(() {
  SharedPreferences.setMockInitialValues({});
});

// Or seed a specific state:
SharedPreferences.setMockInitialValues({'high_score': 50});
```

### 3. There is NO fake for `audioplayers`

`SnakeGame` and `StartScreen` construct `AudioPlayer` directly in `initState`
with no injection point. `SnakeGame` therefore **cannot currently be pumped in
a widget test.**

If asked to test `SnakeGame`, do not fabricate a passing test. Either:
- Test the underlying logic through `GameState` (no widget tree needed), or
- State plainly that the widget is untestable until audio is injectable, and
  propose the injection as separate work (see task T-06 / T-09).

### 4. `MaterialApp` — `home:` and a `/` route entry cannot coexist

```dart
// ❌ Throws: "If the home property is specified, the routes table cannot
//    include an entry for '/'"
MaterialApp(home: child, routes: {Routes.home: (_) => const Scaffold()})

// ✅ Use onGenerateInitialRoutes to build a real stack — required when the
//    screen under test calls popUntil(Routes.home)
MaterialApp(
  initialRoute: Routes.home,
  routes: {
    Routes.home: (_) => const Scaffold(),
    Routes.gameOver: (_) => child,
  },
  onGenerateInitialRoutes: (_) => [
    MaterialPageRoute(
      settings: const RouteSettings(name: Routes.home),
      builder: (_) => const Scaffold(),
    ),
    MaterialPageRoute(
      settings: const RouteSettings(name: Routes.gameOver),
      builder: (_) => child,
    ),
  ],
)
```

### 5. Screens accept constructor fallbacks for route arguments

`GameOverScreen(finalScore: 120, isWin: true)` bypasses `ModalRoute` entirely.
Use it — it is why the game-over tests are straightforward.

## Patterns to follow

### Unit test — domain logic (preferred where possible)

`GameState` imports only `dart:math`, so it needs no widget tree and no mocks.

```dart
test('eating food scores 10 and grows the snake', () {
  final state = GameState(gridWidth: 20, gridHeight: 20)..initializeGame();
  // …
});
```

⚠️ **Steering the snake to the food is non-trivial** — 180° turns are rejected,
so a naive "move toward the target" loop drives into a wall when the food is
behind the head. The existing test uses a helper that falls back to the other
axis:

```dart
final Direction? horizontal = head.x == food.x
    ? null : (head.x < food.x ? Direction.right : Direction.left);
final Direction? vertical = head.y == food.y
    ? null : (head.y < food.y ? Direction.down : Direction.up);

for (final candidate in [horizontal, vertical, Direction.down]) {
  if (candidate == null || _isOpposite(candidate, current)) continue;
  state.setDirection(candidate);
  break;
}
```

Always bound such loops with a step budget and `fail()` if it is exhausted.

### Widget test

```dart
testWidgets('celebrates a score that beats the stored best', (tester) async {
  SharedPreferences.setMockInitialValues({'high_score': 50});

  await tester.pumpWidget(wrap(const GameOverScreen(finalScore: 120)));
  await tester.pump();
  await tester.pump();

  expect(find.text('★ NEW HIGH SCORE! ★'), findsOneWidget);
});
```

### Regression test for a deliberate invariant

When a bug is fixed, lock the invariant. Example — random geometry must not
re-roll on rebuild:

```dart
final first = messageOnScreen();
await tester.pump(const Duration(seconds: 1));  // countdown ticks setState
await tester.pump(const Duration(seconds: 1));
expect(messageOnScreen(), first);
```

## Known coverage gaps — good targets

| Gap | Feasible now? |
|---|---|
| `SnakeGame` widget | ❌ Blocked on audio injection |
| `SnakePainter` rendering | ⚠️ Needs golden-test setup |
| Grid computation in `LayoutBuilder` | ✅ Extract the math and unit-test it |
| `StartScreen` audio lifecycle | ❌ Blocked on audio injection |
| End-to-end navigation | ⚠️ Needs `integration_test/` |
| Win condition (`GameStatus.win`) | ✅ Reachable on a small grid |
| `_isEnding` re-entrancy guard | ❌ Blocked on `SnakeGame` testability |

## Invariants worth locking with tests

- `GameOverScreen` is the SINGLE writer of `high_score` — 3 tests already
  enforce this. Do not add a second writer.
- New-best comparison is **strictly greater** — a tie does not celebrate.
- `snake` getter is unmodifiable.
- `Position` value equality and `Set` behaviour.
- 180° reversals rejected against the **committed** direction.
- `update()` is a no-op when `status != playing`.
- Food never spawns on the snake.

## Deliverable

1. **Test plan** — what you will cover and what you cannot, with reasons.
2. **Tests** — following the patterns above, in the existing files where they
   fit.
3. **Verification** — run and paste:
   ```bash
   flutter analyze   # must be: No issues found
   flutter test      # report the new total
   ```
4. If you add a new test file, follow the naming convention `*_test.dart` under
   `test/`.

## Report honestly

If a target is untestable with the current setup, say so and explain what would
unblock it. **Never write a test that passes without actually exercising the
behaviour.** A test that asserts nothing meaningful is worse than no test — it
manufactures false confidence.
````

---

**Related:** [`bug-fix.md`](./bug-fix.md) · [`refactor.md`](./refactor.md) ·
[`../planning/implementation-progress.md`](../planning/implementation-progress.md#test-coverage)
