# Implementation Progress

> Snapshot of what exists today, verified against the working tree. Companion to
> [tasks.md](./tasks.md) (what to do) and [roadmap.md](./roadmap.md) (in what order).

## Table of Contents

- [Verification Status](#verification-status)
- [Feature Completeness](#feature-completeness)
- [Layer Maturity](#layer-maturity)
- [Test Coverage](#test-coverage)
- [Code Metrics](#code-metrics)
- [Recently Completed](#recently-completed)
- [In Flight](#in-flight)
- [Known Broken or Missing](#known-broken-or-missing)

---

## Verification Status

Last verified against the working tree:

| Check | Command | Result |
|---|---|---|
| Static analysis | `flutter analyze` | ✅ **No issues found** |
| Tests | `flutter test` | ✅ **All tests passed** — 30 tests |
| Android debug build | `flutter build apk --debug` | ✅ Built `app-debug.apk` |
| Font bundling | `unzip -p … FontManifest.json` | ✅ `PressStart2P` registered |
| iOS build | — | ⚠️ Not verified this session |
| Release build | — | ⚠️ Not verified (requires `key.properties`) |

---

## Feature Completeness

| Feature | Status | Notes |
|---|---|---|
| Core snake gameplay | ✅ Complete | Movement, growth, collision, scoring |
| Win condition | ✅ Complete | Fires on a genuinely full board; gold `YOU WIN` title |
| Pause / resume | ⚠️ Functional | No visual overlay — only the button label changes |
| High score persistence | ✅ Complete | Single-writer, strictly-greater rule, 3 regression tests |
| Swipe controls | ✅ Complete | Dominant axis, 50 px/s floor |
| Keyboard controls | ✅ Complete | Arrows + Space |
| On-screen d-pad | ❌ Missing | Swipe is the only touch input |
| Audio — music | ✅ Complete | Menu + gameplay loops |
| Audio — SFX | ✅ Complete | Eat + crash |
| **Mute / volume** | ❌ **Missing** | Auto-plays with no way to disable — [T-04](./tasks.md#t-04--add-a-mute-control) |
| Settings screen | ❌ Missing | Dead placeholder dialog was removed |
| Leaderboard | ❌ Missing | Dialog shows one entry + *"coming soon"* |
| Difficulty progression | ❌ Missing | `_gameDuration` is a fixed 200 ms const |
| Onboarding | ⚠️ Weak | HOW TO PLAY is buried behind a menu button |
| Localization | ❌ Missing | Mixed EN/ID hardcoded strings |
| Landscape support | ⚠️ Contradictory | Layout exists but portrait lock makes it unreachable on mobile |

---

## Layer Maturity

| Layer | Maturity | Assessment |
|---|---|---|
| Domain logic (`GameState`) | 🟢 **Strong** | Zero Flutter deps, 23 unit tests, clear invariants |
| Rendering (`SnakePainter`) | 🟢 Good | Correct `shouldRepaint`, `RepaintBoundary`, snapshot pattern |
| Navigation | 🟢 Good | Centralised `Routes`, constant stack depth, no leaks |
| Persistence | 🟡 Adequate | Works and is tested, but no repository — reached from 3 widgets |
| State management | 🟡 Adequate | `setState` is fine at this scale; `GameState` in `build()` is a real bug |
| Colour system | 🟢 Good | `AppColors` is a proper token file |
| Spacing / typography | 🔴 **Weak** | No scale. Three competing sizing systems |
| Component reuse | 🔴 Weak | One extracted widget; ~350 duplicated lines |
| Accessibility | 🟡 Partial | Semantics + touch targets done; font scaling and contrast are not |
| Error handling | 🔴 Weak | `try/catch` + `debugPrint`; nothing surfaced to the user |
| Build config | 🟡 Adequate | Signing correct; SDK levels unpinned, stale identifiers |
| Security | 🔴 **Blocked** | Committed keystore password, unremediated |
| CI/CD | 🔴 Absent | No pipeline of any kind |
| Networking / auth / DB | ⚪ N/A | Deliberately absent — offline game |

---

## Test Coverage

**30 tests, all passing.** From zero — the previous suite did not compile
(`package:retro_snake_app/…` vs. the actual package name `retro_snake`).

### `test/game_state_test.dart` — 23 unit tests

| Group | Tests | Covers |
|---|---|---|
| `Position` | 2 | Value equality, `Set` key behaviour |
| `initializeGame` | 4 | Length, bounds, food placement, reset |
| `setDirection` | 3 | Perpendicular turns, 180° rejection, input while paused |
| `movement` | 2 | Head advance, no-op after game over |
| `collisions` | 3 | Right wall, top wall, survivable tight turn |
| `scoring and food` | 3 | +10 and growth, flag consumption, food never on snake |
| `pause` | 2 | Toggle, no-op when terminal |
| `high score` | 2 | Set, survives reset |
| *(top level)* | 1 | `snake` getter is unmodifiable |

### `test/widget_test.dart` — 7 widget tests

| Group | Tests | Covers |
|---|---|---|
| `RetroSnakeApp` | 3 | Menu renders, **font family registered**, dialog open/close |
| `GameOverScreen` | 4 | ★ banner shown / suppressed, persistence, `YOU WIN` vs `GAME OVER`, stable motivational text |

### Coverage gaps

| Untested | Why it matters |
|---|---|
| `SnakeGame` widget | ⚠️ Largest gap. No fake for `audioplayers`, so the screen cannot be pumped |
| `SnakePainter` | No golden tests |
| `StartScreen` audio lifecycle | Same plugin-fake problem |
| Navigation flows end-to-end | No `integration_test/` directory |
| Grid computation | The `LayoutBuilder` sizing math is untested |

⚠️ **Testing constraint to know:** `StartScreen` and `GameOverScreen` run
infinite `repeat()` animations, so **`pumpAndSettle()` never settles**. All
widget tests must use `pump()` with explicit durations. `GameOverScreen`
additionally runs a 10 s auto-return countdown — `pumpAndSettle` would navigate
the screen away before assertions run.

---

## Code Metrics

| File | Lines | Note |
|---|---|---|
| `lib/ui/start_screen.dart` | 755 | God widget |
| `lib/ui/game_over_screen.dart` | 688 | God widget |
| `lib/game/snake_game.dart` | 511 | Loop + input + audio + lifecycle + layout |
| `lib/game/snake_painter.dart` | 298 | |
| `lib/game/game_state.dart` | 224 | Domain |
| `lib/main.dart` | 82 | |
| `lib/ui/common/retro_button.dart` | 75 | |
| `lib/ui/app_colors.dart` | 16 | |
| **`lib/` total** | **2,649** | was 3,042 |
| `test/` total | 404 | was 27 (non-compiling) |

| Metric | Before | Now |
|---|---|---|
| Analyzer issues | 49 (2 errors) | **0** |
| Passing tests | 0 | **30** |
| Deprecated `withOpacity` | 42 | **0** |
| Audio asset size | 14 MB | **5.0 MB** |
| Inline `'PressStart2P'` strings | 35 | 20 (now redundant — theme sets it) |
| `TODO`/`FIXME`/`HACK` markers | 1 | 2 (1 added deliberately, 1 stale scaffold) |

---

## Recently Completed

Working-tree changes, not yet committed. Full detail in
[changelog.md](./changelog.md#unreleased).

| # | Item | Verified by |
|---|---|---|
| 1 | Security remediation **documented** (not executed) | `SECURITY_REMEDIATION.md` |
| 2 | Retro font actually renders | `FontManifest.json` in the built APK + widget test |
| 3 | Test suite compiles and passes | `flutter test` → 30 passed |
| 4 | ★ NEW HIGH SCORE banner reachable | 3 widget tests |
| 5 | Death animation + crash sound play | Manual reasoning; nav moved out of `build()` |
| 6 | Start-screen audio survives backgrounding | Code review |
| 7 | Audio 14 MB → 5.0 MB | `ls -la assets/sounds` |
| 8 | Hot-loop `debugPrint` spam removed | `grep` → 4 remaining, all error paths |
| 9 | All 49 analyzer issues cleared | `flutter analyze` |
| 10 | `Random()` moved out of build methods | Regression test |
| 11 | `shouldRepaint` + `RepaintBoundary` | Code review |
| — | Win state displays correctly (`isWin` now read) | Widget test |
| — | Navigation stack no longer grows | `popUntil` |

---

## In Flight

**Nothing is currently in progress.** The working tree is clean of partial work.

| Item | State |
|---|---|
| Working tree | 14 modified files + 2 new (`SECURITY_REMEDIATION.md`, `test/game_state_test.dart`) + `.ai/` |
| Committed | ❌ Not yet |
| Branch | `main` |
| ⚠️ `origin/feature/movement-button` | **Diverged and unmerged** — see [T-19](./tasks.md#t-19--review-the-diverged-feature-branch) |

---

## Known Broken or Missing

Ranked by user impact.

| # | Issue | Impact | Task |
|---|---|---|---|
| 1 | Keystore password committed to git | **Security** | [T-01](./tasks.md#t-01--remediate-the-committed-keystore-password) |
| 2 | No mute for auto-playing audio | High | [T-04](./tasks.md#t-04--add-a-mute-control) |
| 3 | Layout change mid-run resets the game | High | [T-06](./tasks.md#t-06--move-gamestate-out-of-build) |
| 4 | Default Flutter launcher icon | Store rejection risk | [T-02](./tasks.md#t-02--replace-the-default-launcher-icon) |
| 5 | Menu high score goes stale after `popUntil` | Medium | [T-05](./tasks.md#t-05--fix-the-stale-high-score-on-the-menu) |
| 6 | Back from `/game` discards the score | Medium | [T-07](./tasks.md#t-07--persist-the-score-when-a-run-is-abandoned) |
| 7 | Font scaling defeated; 6 px text exists | Medium (a11y) | [T-12](./tasks.md#t-12--accessibility-pass) |
| 8 | Dim text below WCAG AA contrast | Medium (a11y) | [T-12](./tasks.md#t-12--accessibility-pass) |
| 9 | No reduced-motion support | Medium (a11y) | [T-12](./tasks.md#t-12--accessibility-pass) |
| 10 | Privacy policy overstates data collection | Compliance | [T-03](./tasks.md#t-03--reconcile-the-privacy-policy-with-the-implementation) |
| 11 | Mixed EN/ID copy, duplicated string | Medium | [T-17](./tasks.md#t-17--localization) |
| 12 | ~350 duplicated widget lines | Maintainability | [T-11](./tasks.md#t-11--extract-duplicated-widgets) |
| 13 | No spacing/type/radius tokens | Maintainability | [T-10](./tasks.md#t-10--design-tokens-spacing-radius-typography) |
| 14 | `SnakeGame` widget untested | Risk | [T-06](./tasks.md#t-06--move-gamestate-out-of-build) enables it |
| 15 | No CI | Process | [T-18](./tasks.md#t-18--ci-pipeline) |
| 16 | SDK levels unpinned | Build fragility | [T-13](./tasks.md#t-13--clean-up-build-configuration) |
| 17 | 39 outdated dependencies | Maintenance | [T-20](./tasks.md#t-20--upgrade-dependencies) |
| 18 | 2 unused dependencies | Bloat | [T-14](./tasks.md#t-14--remove-unused-dependencies) |
| 19 | Portrait lock vs. landscape layout | Dead code | [T-15](./tasks.md#t-15--resolve-the-orientation-contradiction) |

---

**Related:** [tasks.md](./tasks.md) · [roadmap.md](./roadmap.md) ·
[changelog.md](./changelog.md)
