# Prompt — Implement a Feature

Reusable prompt for adding a feature to Retro Snake while respecting the
existing architecture.

---

## Table of Contents

- [Usage](#usage)
- [Prompt](#prompt)

---

## Usage

Copy the block below, fill in `{{FEATURE}}`, and paste.

---

## Prompt

````markdown
You are a Senior Flutter Engineer working on **Retro Snake**, an offline
single-player arcade game (package `retro_snake`, ~2,650 lines in `lib/`).

## Feature to implement

{{FEATURE}}

## Before writing any code

1. Read `.ai/memory.md` for the architectural ground rules.
2. Read the relevant `.ai/context/*.md` for the layer you are touching.
3. Inspect the actual files. Do not assume — this project has several
   deliberate patterns that look like bugs.
4. State your plan and wait for approval before implementing.

## Non-negotiable constraints

**Architecture**
- There is NO state-management package, NO DI container, NO networking, NO
  database. Do not add one without explicit approval.
- `lib/game/game_state.dart` imports ONLY `dart:math`. Never add a Flutter
  import to it — that zero-dependency property is why 23 unit tests run without
  a widget tree. If you need change notification, wrap it in a
  `GameController extends ChangeNotifier` that owns a plain `GameState`.
- Business logic goes in `GameState`. Widgets orchestrate; they do not compute
  game rules.

**Persistence**
- `GameOverScreen` is the SINGLE WRITER of the `high_score` key. Writing it
  anywhere else breaks the "is this a new best?" comparison and three
  regression tests. See `.ai/context/local-storage.md#single-writer-rule`.

**UI**
- Colours come from `AppColors`. Never a raw `Color(0x…)` in a widget.
- Every neon element gets a matching glow (`BoxShadow` or `MaskFilter.blur` of
  the same hue). See `.ai/context/design-principles.md#the-glow-formula`.
- Colour semantics: green = the player, purple = the goal/record, blue = snake
  body & secondary actions, gold = celebration, red = failure.
- Use `withValues(alpha:)`. `withOpacity` is deprecated and has been fully
  removed — do not reintroduce it.
- Scores render as `value.toString().padLeft(6, '0')`.
- `FontWeight.normal` only — the pixel face has one weight.
- Interactive elements are >= 48 px tall.
- Font family is inherited from `ThemeData`. Do not add
  `fontFamily: 'PressStart2P'` to new `TextStyle`s.

**Animation & randomness**
- Generate random geometry ONCE in `initState` into a `late final` field. Never
  call `Random()` or `DateTime.now()` inside `build` or an `AnimatedBuilder` —
  `GameOverScreen`'s 1 Hz countdown `setState` will reshuffle it. There is a
  regression test for this.

**Lifecycle**
- `dispose()` is the SOLE owner of `AudioPlayer` lifetime. Lifecycle callbacks
  may call `stop()`, never `dispose()`.
- Resume must NOT auto-unpause the game.
- Disposal order: cancel Timers → remove observer → stop+dispose
  AnimationControllers → `unawaited(player.dispose())` → dispose
  FocusNode/ScrollController → `super.dispose()`.
- Guard every periodic callback on `mounted`.

**Navigation**
- Use the `Routes` constants in `main.dart`. Never string literals.
- Return to home with `popUntil(ModalRoute.withName(Routes.home))`, never
  `pushReplacementNamed('/')` — that stacks a second `StartScreen` and leaks
  its controllers, timer, and audio player.

**Naming**
- Files `snake_case.dart`; classes `UpperCamelCase`; private members
  `_leading`; private file consts `_kLowerCamel`; build helpers `_buildX()`
  returning `Widget`.

## Deliverable

1. **Plan** — affected files, architecture impact, risks, step-by-step
   approach. Wait for approval.
2. **Implementation** — smallest coherent change. Do not rewrite working code.
3. **Tests**
   - Domain logic → `test/game_state_test.dart` (no widget tree needed).
   - UI → `test/widget_test.dart`.
   - ⚠️ `pumpAndSettle()` NEVER settles on `StartScreen` or `GameOverScreen` —
     both run infinite `repeat()` animations, and `GameOverScreen` also runs a
     10 s auto-return countdown that will navigate away. Use `pump()` with
     explicit durations.
   - Use `SharedPreferences.setMockInitialValues({})` in `setUp`.
   - There is no fake for `audioplayers`, so `SnakeGame` cannot currently be
     pumped. Say so rather than faking a passing test.
4. **Verification** — run and report:
   ```bash
   flutter analyze   # must be: No issues found
   flutter test      # must be: All tests passed
   ```
5. **Docs** — update the affected `.ai/context/*.md` and
   `.ai/planning/changelog.md` (Unreleased).

## Report honestly

If a step is blocked, say so and finish everything that is not. If tests fail,
paste the output. Never claim verification you did not run.
````

---

**Related:** [`refactor.md`](./refactor.md) · [`generate-tests.md`](./generate-tests.md) ·
[`../memory.md`](../memory.md)
