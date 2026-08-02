# Changelog

> Reconstructed from git history and `pubspec.yaml`. This project has **no
> tags** and no previously maintained changelog — entries below are inferred
> from commit messages and code state, and are labelled where inference was
> required.

## Table of Contents

- [Format](#format)
- [Unreleased](#unreleased)
- [1.2.0+6](#120---6)
- [1.1.x](#11x--build-5)
- [1.0.2+4](#102--4)
- [1.0.x](#10x--initial)
- [Branch Topology](#branch-topology)

---

## Format

Loosely [Keep a Changelog](https://keepachangelog.com/). Versions map to the
`version:` field in `pubspec.yaml` (`buildName+buildNumber`).

⚠️ **No git tags exist.** Version boundaries below are inferred from commit
messages that mention version bumps. Treat them as approximate.

---

## Unreleased

Working-tree changes not yet committed. Verified state: `flutter analyze` clean,
30 tests passing, debug APK builds.

### Security

- **Documented** a committed keystore password in `.env`
  ([`SECURITY_REMEDIATION.md`](../../SECURITY_REMEDIATION.md)). ⚠️ **Not yet
  remediated** — the file and git history are unchanged.

### Fixed

- **The retro font now renders.** `PressStart2P` was bundled as a plain asset
  but the `fonts:` block in `pubspec.yaml` was commented out, so all 35
  `fontFamily: 'PressStart2P'` references silently fell back to the platform
  sans-serif. Registered under `flutter: fonts:` and verified in the built APK's
  `FontManifest.json`.
- **★ NEW HIGH SCORE ★ banner is reachable again.** `SnakeGame` wrote
  `high_score` before navigating, so `GameOverScreen`'s comparison always saw
  the already-updated value. `GameOverScreen` is now the single writer.
- **Death animation and crash sound play.** A post-frame callback in
  `_buildGameStateButton` navigated one frame after death, cutting both off.
  Navigation now lives solely in `_endGame()`.
- **Start-screen audio survives backgrounding.** The lifecycle handler called
  `dispose()` on background and then played on the disposed player at resume,
  double-disposing in `dispose()`. Now `stop()` only.
- **Resume no longer auto-unpauses.** `didChangeAppLifecycleState` called
  `togglePause()` unconditionally.
- **Motivational message no longer flickers.** `Random()` ran inside `build`,
  and the 1 Hz countdown `setState` reshuffled it ten times. Random geometry is
  now generated once in `initState`.
- **Win state displays correctly.** `isWin` was passed in route arguments but
  never read; a win showed "GAME OVER". Now shows `YOU\nWIN` in gold.
- **Navigation stack no longer grows.** `pushReplacementNamed('/')` stacked a
  second `StartScreen` per round, leaking three `AnimationController`s, a
  `Timer`, and an `AudioPlayer` each time. Replaced with `popUntil`.

### Changed

- Win condition fires when the board is genuinely full, not one cell early.
  ⚠️ **Behaviour change** — the last cell is now completable.
- Audio re-encoded to 96 kbps mono: **14 MB → 5.0 MB**.
- `GameState` uses a parallel `Set<Position>` for O(1) collision checks; food
  placement switches from retry-loop to exact free-cell indexing when the board
  is ≥ 75% full.
- `SnakePainter.shouldRepaint` compares a value snapshot instead of returning
  `true`; the glitch animation drives repaints via `super(repaint:)`.
- `ScanLinePainter` repaints only when `progress` changes; its per-line `Paint`
  allocation (~200/frame) hoisted out of the loop.
- Removed the nested `ScreenUtilInit` in `snake_game.dart`.
- Added `RepaintBoundary` around the game canvas.
- Route names centralised in `Routes` (`main.dart`).

### Added

- `test/game_state_test.dart` — 23 unit tests for domain logic.
- `test/widget_test.dart` — 7 widget tests, including regressions for the
  high-score and motivational-text bugs.
- `Semantics` labels on score readouts and buttons.
- `SECURITY_REMEDIATION.md`.
- `.ai/` documentation knowledge base (this directory).

### Removed

- Dead `_showSettingsDialog` (unreachable — no SETTINGS button existed).
- `GameWrapper` — its `PopScope` callback could never fire with `canPop: true`.
- Dead `onGenerateRoute` branch for `/game-over` (the `routes:` table always won).
- All 42 deprecated `withOpacity` calls → `withValues(alpha:)`.
- ~60 lines of collision logging from `GameState.update()`.
- Duplicate class name: `game_over_screen.dart`'s painter renamed to
  `StaticScanLinePainter`.

**Net:** `lib/` 3,042 → 2,649 lines. Analyzer issues 49 → 0. Tests 0 → 30.

---

## 1.2.0 — +6

> `version: 1.2.0+6 # MINOR: Refactored UI with Retro theme and fixed gameplay bugs`

Merged via PR #2 from `feature/retro-ui-refactor` (`6b961ab`) — the current
`main` HEAD.

### Added
- Centralised colour palette `AppColors` (`0781697`).
- Reusable `RetroButton` component (`0781697`).

### Changed
- UI refactored to the retro theme (`0781697`).
- Audio player disposal safety hardened; background-music playback logic
  refined (`a2abc2e`).
- Background music handling on app lifecycle transitions and game-state changes
  (`27816d9`).

---

## 1.1.x — build 5

> ⚠️ Version numbers inferred; no commit explicitly states `1.1.x`.

Merged via PR #1 from `copilot/fix-game-status-and-ui-glitches` (`bbfe007`).

### Added
- Game **win** detection (`71ee19c`).
- Font validation with monospace fallback (`71ee19c`).

### Fixed
- Win-condition threshold corrected (`3447e45`).
- Glitch randomness improved (`3447e45`, `71ee19c`).

> Historical note: the font-validation logic added here checked
> `rootBundle.load()` for a path that resolved because the `.ttf` was listed as
> a plain asset — so it reported success for a family Flutter could not render.
> The real defect was the commented-out `fonts:` block. Removed in *Unreleased*.

---

## 1.0.2 — +4

> `ed59f49 Bump version to 1.0.2+4 for hotfix: adjust game area to square and resize`

### Fixed
- Game area adjusted to square and resized (hotfix).

---

## 1.0.x — initial

| Commit | Change |
|---|---|
| `a113c41` | `SnakePainter` refactored to instance variables; `ScreenUtil` integrated for responsive design; `StartScreen` gained audio playback and the how-to-play dialog; sound assets added |
| `7912eb1` | `SnakeGame` controls updated, button styling improved, start-screen footer text changed |
| `04f721f` | Initial project files: environment configuration, privacy policy, Android/iOS setup ⚠️ **This commit introduced the tracked `.env` containing the keystore password** |
| `281ba8e` | `init` |

---

## Branch Topology

| Ref | Head | Status |
|---|---|---|
| `main` | `6b961ab` | Current. Merge of PR #2 |
| `origin/feature/movement-button` | `cc95fab` ("publish") | **Diverged, unmerged** |

⚠️ **`origin/feature/movement-button` contains work not on `main`**, including:

```
d155fa9 refactor: Remove `flutter_screenutil` and `SnakePainter` insets to resolve
        UI overflow and rendering issues, and make game controls scrollable.
```

That branch removes `flutter_screenutil` — a change that directly overlaps with
[design-principles.md](../context/design-principles.md#the-three-sizing-systems)
and roadmap item 12, which proposes converging on **one** sizing system. The
branch name also suggests on-screen movement buttons, which relates to the
accessibility gap noted in
[ui-system.md](../context/ui-system.md#accessibility) (swipe is currently the
only touch input).

**Before starting roadmap item 12 or 20, review this branch** — it may already
contain part of the work, and merging it after a parallel refactor would
conflict heavily. Tracked in [tasks.md](./tasks.md).

---

**Related:** [roadmap.md](./roadmap.md) · [tasks.md](./tasks.md) ·
[implementation-progress.md](./implementation-progress.md) ·
[release-process.md](../context/release-process.md)
