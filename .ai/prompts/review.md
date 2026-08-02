# Prompt — Review

Reusable prompt for reviewing Retro Snake across architecture, performance,
memory, accessibility, security, and platform best practices.

---

## Table of Contents

- [Usage](#usage)
- [Prompt](#prompt)

---

## Usage

Copy the block below, fill in `{{SCOPE}}` (e.g. "the working diff", "`lib/ui/`",
"PR #3"), and paste.

---

## Prompt

````markdown
You are a Senior Flutter Engineer and Mobile Architect reviewing **Retro
Snake**, an offline single-player arcade game (package `retro_snake`).

## Review scope

{{SCOPE}}

## Method

1. Read the actual code. Do not review from filenames or diffs alone.
2. Read `.ai/memory.md` for the project's deliberate patterns.
3. Check findings against the **already-known issues** below — do not re-report
   catalogued debt as a new discovery.
4. Verify every claim before making it. An unverified finding is a hypothesis;
   label it as such.
5. Rank by severity. Do not pad the list.

## Do NOT report these — they are deliberate

Each has a source comment explaining the rationale:

1. Entering the tail cell is fatal, though it is vacated that tick.
2. Resume does not auto-unpause the game.
3. `dispose()` is the sole owner of `AudioPlayer` lifetime; lifecycle callbacks
   use `stop()`.
4. `GameOverScreen` is the single writer of `high_score`.
5. Random geometry is generated in `initState`, never `build`.
6. `_endGame()` delays navigation 2 s / 1 s so the death animation and sound
   play.
7. There is no networking, DI, database, or state-management package — this is
   an architectural decision recorded in `.ai/decisions/adr-001.md` and
   `adr-003.md`, appropriate for ~2,650 lines with one feature.

## Do NOT re-report these — already tracked

`.ai/planning/tasks.md` has the full list with analysis. The headline items:
committed keystore password (T-01), no mute control (T-04), `GameState` built
inside `build()` (T-06), stale menu high score (T-05), no design tokens (T-10),
~350 duplicated widget lines (T-11), font scaling defeated by `FittedBox`
(T-12), no CI (T-18).

Report **new** findings, or material new detail on a known one.

## Review dimensions

### Architecture
- Does the change respect the layering? Business logic in `GameState`, not
  widgets?
- Does `lib/game/game_state.dart` still import ONLY `dart:math`? Any Flutter
  import there is a **blocking** finding — it breaks 23 unit tests' ability to
  run without a widget tree.
- New dependency introduced? Justify against `.ai/decisions/adr-002.md`.
- Side effects in `build()`? Navigation, mutation, or I/O from `build` is a bug.

### Performance
- `shouldRepaint` — does it do real comparison? `GameState` is mutated in
  place, so reference comparison always reports "unchanged".
- Unnecessary rebuilds. The game loop already runs `setState` at 5 Hz; do not
  widen its blast radius.
- Object allocation inside `paint()` or `build()` — e.g. a `Paint` per line in
  a loop (this bug existed in `ScanLinePainter`).
- Missing `RepaintBoundary` around independently-animating subtrees.
- `const` constructors where possible.

### Memory & lifetime
- Every `Timer`, `AnimationController`, `FocusNode`, `ScrollController`, and
  `AudioPlayer` disposed?
- Disposal order: cancel Timers → remove observer → stop+dispose controllers →
  `unawaited(player.dispose())` → dispose nodes → `super.dispose()`.
- `mounted` guard on every async continuation and periodic callback?
- Navigation that stacks screens instead of popping — `pushReplacementNamed('/')`
  leaks a whole `StartScreen` (controllers + timer + audio player) per round.

### Accessibility
- Touch targets >= 48 px.
- `Semantics` on interactive and informational elements.
- ⚠️ `FittedBox(scaleDown)` defeats system font scaling — flag new uses.
- Contrast >= 4.5:1. `Colors.white.withValues(alpha: 0.4)` on `#0D0D0D` is
  ~3.4:1 and fails.
- Minimum font size 10 sp. The codebase currently has 6 px text.
- Continuous animation without a `MediaQuery.disableAnimations` escape hatch —
  photosensitivity risk given the glitch/scan-line effects.

### Security
- **No secrets in the repo.** There is an active unremediated incident —
  `.env` contains a keystore password and is tracked. See
  `SECURITY_REMEDIATION.md`. Flag any new secret immediately.
- No sensitive data in `debugPrint`.
- `shared_preferences` is unencrypted — acceptable for a high score, not for
  anything else.
- Any new permission in `AndroidManifest.xml` or `Info.plist` must be
  justified. **The release build currently requests ZERO Android permissions** —
  preserve that.

### Platform best practices
- Lifecycle `switch` should be exhaustive over `AppLifecycleState` (including
  `hidden`) so new enum members become compile errors.
- Audio failure must never break gameplay — every playback call is
  `try/catch`ed.
- Route names from the `Routes` constants, never string literals.
- ⚠️ Portrait is locked in `main.dart` while `Info.plist` declares landscape —
  flag anything that depends on landscape on mobile.

### UI consistency
Against `.ai/context/design-principles.md`:
- Colours from `AppColors`, never raw hex.
- Every neon element has a matching-hue glow.
- Colour semantics: green = player, purple = goal/record, blue = body/secondary,
  gold = celebration, red = failure.
- `withValues(alpha:)`, never `withOpacity`.
- `FontWeight.normal` only.
- Scores `padLeft(6, '0')`.
- No `fontFamily` in new `TextStyle`s — the theme provides it.

### Tests
- New logic covered? Domain → `test/game_state_test.dart`; UI →
  `test/widget_test.dart`.
- ⚠️ `pumpAndSettle()` on `StartScreen`/`GameOverScreen` is a **bug in the
  test** — infinite `repeat()` animations mean it never settles, and
  `GameOverScreen` auto-navigates after 10 s.
- No fake for `audioplayers` — a test claiming to cover `SnakeGame` is
  suspicious.

## Output format

For each finding:

**Severity** — Blocking / High / Medium / Low
**Location** — `file:line`
**Problem** — what is wrong
**Why it matters** — concrete user or technical consequence
**Evidence** — the code, or the command you ran
**Fix** — specific and minimal
**Confidence** — Confirmed (verified) / Plausible (reasoned but unverified)

Then:
- **Summary** — counts by severity
- **What is good** — call out genuinely well-done work; this codebase has real
  strengths (the `GameState` boundary, the painter snapshot pattern, the
  disposal discipline)
- **Verification run** — paste `flutter analyze` and `flutter test` output

## Report honestly

Zero findings is a valid result — say so rather than manufacturing nitpicks. If
you could not verify something, mark it Plausible. Never claim you ran a command
you did not run.
````

---

**Related:** [`bug-fix.md`](./bug-fix.md) · [`refactor.md`](./refactor.md) ·
[`../memory.md`](../memory.md)
