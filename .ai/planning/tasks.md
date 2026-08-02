# Tasks

> Actionable backlog. Every item traces to a specific file, line, or verified
> absence. Strategy and sequencing live in [roadmap.md](./roadmap.md); current
> state lives in [implementation-progress.md](./implementation-progress.md).

## Table of Contents

- [Code Markers Found](#code-markers-found)
- [P0 — Blocking](#p0--blocking)
- [P1 — Correctness & Product](#p1--correctness--product)
- [P2 — Quality & Consistency](#p2--quality--consistency)
- [P3 — Nice to Have](#p3--nice-to-have)
- [Task Summary](#task-summary)

---

## Code Markers Found

Automated scan of `lib/`, `test/`, and `android/` for
`TODO | FIXME | HACK | BUG | OPTIMIZE | XXX`.

**Result: 2 markers total.** The codebase is not littered with debt markers —
most debt here is *undocumented*, which is why this file exists.

| Marker | Location | Text | Task |
|---|---|---|---|
| `TODO` | `lib/game/snake_game.dart:380` | `TODO(retro-snake): move this out of build() — a constraint change mid-run currently resets the game. See audit P1-1.` | [T-06](#t-06--move-gamestate-out-of-build) |
| `TODO` | `android/app/build.gradle.kts:25` | `TODO: Specify your own unique Application ID` | [T-13](#t-13--clean-up-build-configuration) |

`FIXME`, `HACK`, `BUG`, `OPTIMIZE`, and `XXX`: **zero occurrences.**

The `android/` marker is **stale** — `applicationId` *is* set to
`dev.pengg.retro_snake_app` on the very next line. It is Flutter scaffold
boilerplate that was never cleaned up.

---

## P0 — Blocking

### T-01 — Remediate the committed keystore password
**Status:** 📋 Documented, not executed · **Effort:** 1–2 h · **Risk:** History rewrite is destructive

`.env` is tracked in git (since `04f721f`) and contains
`keystorePassword` / `keystoreAlias`. Remote is public-facing GitHub. Full
procedure in [`SECURITY_REMEDIATION.md`](../../SECURITY_REMEDIATION.md).

- [ ] Rotate the keystore password (`keytool -storepasswd`, `-keypasswd`)
- [ ] Enrol in Play App Signing / request upload-key reset if the repo is public
- [ ] `git rm --cached .env`
- [ ] Add `.env`, `*.jks`, `*.keystore`, `android/key.properties` to `.gitignore`
- [ ] Purge history with `git filter-repo` (coordinate — rewrites every SHA after `04f721f`)
- [ ] Enable GitHub secret scanning + push protection

> Rotation, not history rewriting, is what closes the exposure. Forks and
> GitHub's object cache survive a force-push.

**Files:** `.env`, `.gitignore`, git history

---

### T-02 — Replace the default launcher icon
**Status:** ❌ Not started · **Effort:** 1 h · **Risk:** Low

`AndroidManifest.xml` points at `@mipmap/ic_launcher`, which is still the stock
Flutter icon. `ios/Runner/Assets.xcassets/LaunchImage.imageset/` is also the
default placeholder. **Store rejection risk on both platforms.**

- [ ] Design a launcher icon consistent with the neon palette
- [ ] Generate all densities (consider `flutter_launcher_icons`)
- [ ] Replace the iOS launch image

**Files:** `android/app/src/main/res/mipmap-*/`, `ios/Runner/Assets.xcassets/`

---

### T-03 — Reconcile the privacy policy with the implementation
**Status:** ❌ Not started · **Effort:** 30 min · **Risk:** Low

`PRIVACY_POLICY.md` §4 states the app *"dapat menampilkan iklan atau menggunakan
layanan analitik pihak ketiga"*. **Neither exists** — verified against
`pubspec.yaml` and a source scan
([platform-services.md](../context/platform-services.md#not-implemented)).

A Play Data Safety declaration that contradicts the shipped binary is a
compliance problem.

- [ ] Rewrite §4 to describe what the app actually does (collects nothing, no network)
- [ ] Note that `high_score` is stored locally and never transmitted

**Files:** `PRIVACY_POLICY.md`

---

## P1 — Correctness & Product

### T-04 — Add a mute control
**Status:** ❌ Not started · **Effort:** 4–6 h · **Impact:** High

The app auto-plays a looping music track on launch with **no way to disable
it**. There is no settings screen — the one that existed showed hardcoded text
(`Sound: ON`) reflecting no real state, and was deleted as dead code.

Most common one-star driver for a mobile game.

- [ ] `SettingsRepository` over `SharedPreferences` (also fixes [T-09](#t-09--introduce-a-storage-repository))
- [ ] Persist `sound_enabled`
- [ ] Gate all four playback call sites
- [ ] Add a SETTINGS entry to the menu + a `RetroDialog` ([T-11](#t-11--extract-duplicated-widgets))
- [ ] Mute toggle reachable from the game screen too

**Files:** `lib/ui/start_screen.dart`, `lib/game/snake_game.dart`, new `lib/data/settings_repository.dart`

---

### T-05 — Fix the stale high score on the menu
**Status:** ❌ Not started · **Effort:** 1 h · **Impact:** Medium, user-visible

`_goToMainMenu()` uses `popUntil`, returning to the **existing** `StartScreen`
instance. `initState` does not re-run, so `_loadHighScore()` is never called
again — the menu shows the pre-game value until the app is relaunched.

Detail: [local-storage.md](../context/local-storage.md#known-issues) issue 3.

- [ ] Add a `RouteObserver` + `RouteAware.didPopNext()`, or return a result from the popped route
- [ ] Widget test: set a high score, return to menu, assert the new value renders

**Files:** `lib/ui/start_screen.dart`, `lib/main.dart`

---

### T-06 — Move `GameState` out of `build()`
**Status:** ❌ Not started · **Effort:** 1–2 days · **Impact:** High
**Marker:** `lib/game/snake_game.dart:380`

`GameState` is constructed inside `LayoutBuilder.builder`, keyed on the computed
`gridHeight`. Any constraint change — keyboard, split-screen, system-bar inset —
**silently resets the run to score 0**.

This is the highest-leverage fix in the codebase. Doing it properly means the
`ChangeNotifier` refactor (roadmap item 18), which also eliminates the 5 Hz
full-subtree rebuild.

- [ ] Decide grid dimensions once (first layout or a fixed aspect ratio)
- [ ] Own `GameState` in `initState`, not `build`
- [ ] Make `GameState` a `ChangeNotifier`; drive the painter via `repaint:`
- [ ] Replace bare `setState(() {})` with targeted listeners
- [ ] Test: change constraints mid-run, assert score is preserved

**Files:** `lib/game/snake_game.dart`, `lib/game/game_state.dart`, `lib/game/snake_painter.dart`

---

### T-07 — Persist the score when a run is abandoned
**Status:** ❌ Not started · **Effort:** 2 h · **Impact:** Medium

Pressing system back from `/game` pops to the menu and **discards the score**,
because persistence lives on `GameOverScreen`, which is never reached.

⚠️ Must not break the single-writer rule — see
[local-storage.md](../context/local-storage.md#single-writer-rule). Route
through the same repository, not a second `setInt` call site.

- [ ] `PopScope` on `/game` with a confirm dialog, or
- [ ] Persist via `ScoreRepository` on dispose
- [ ] Keep the three existing high-score regression tests green

**Files:** `lib/game/snake_game.dart`

---

### T-08 — Decide the tail-follow rule
**Status:** 🤔 Product decision needed · **Effort:** 30 min once decided

Entering the tail cell is currently fatal, even though that cell is vacated in
the same tick. Most Snake implementations allow it. Deliberately preserved and
marked in `game_state.dart`.

- [ ] Product decision: match classic Snake, or keep the stricter rule?
- [ ] If changed: update the collision check, `business-rules.md` BR-08, and add a test

**Files:** `lib/game/game_state.dart`

---

## P2 — Quality & Consistency

### T-09 — Introduce a storage repository
**Status:** ❌ Not started · **Effort:** 3 h

`SharedPreferences.getInstance()` is called directly from three widgets, and
`'high_score'` is a magic string repeated at four sites. No DI exists.

- [ ] `ScoreRepository` with `Future<int> readHighScore()` / `Future<bool> submitScore(int)`
- [ ] Move the "strictly greater" rule into the repository
- [ ] Constant for the key
- [ ] Unit-test with `SharedPreferences.setMockInitialValues`

**Files:** new `lib/data/score_repository.dart`, 3 call sites

---

### T-10 — Design tokens: spacing, radius, typography
**Status:** ❌ Not started · **Effort:** 1–2 days

`AppColors` is the only token file. Spacing uses ten ad-hoc values plus computed
ratios; font sizes span 6–64 px with no scale; `ThemeData.textTheme` is defined
but **used by no widget**.

⚠️ **Check `origin/feature/movement-button` first** — it contains
`d155fa9 refactor: Remove flutter_screenutil…`, which overlaps directly.

- [ ] `AppSpacing`, `AppRadius`, `AppTypography`
- [ ] Wire a real `TextTheme`; delete the ~20 remaining inline `fontFamily` strings (now redundant — the theme sets it)
- [ ] **Converge on one sizing system** — see [design-principles.md](../context/design-principles.md#the-three-sizing-systems)
- [ ] Floor font sizes at 10 sp

**Files:** new `lib/ui/theme/*`, all UI files

---

### T-11 — Extract duplicated widgets
**Status:** ❌ Not started · **Effort:** 1 day

~350 duplicated lines. Full ranking in
[components.md](../context/components.md#extraction-candidates).

- [ ] `RetroDialog` (~250 lines — two dialogs re-derive four font sizes each)
- [ ] `RetroScanlines` (merges `ScanLinePainter` + `StaticScanLinePainter`)
- [ ] `RetroGlitchOverlay`, `RetroGlitchTitle`
- [ ] `ScoreCard`

**Files:** new `lib/ui/common/*`, `start_screen.dart`, `game_over_screen.dart`

---

### T-12 — Accessibility pass
**Status:** ⚠️ Partial · **Effort:** 1 day

Done: `RetroButton` semantics, score-column semantics, 48 px touch targets.

Remaining:

- [ ] Remove the ~15 `FittedBox(scaleDown)` wrappers that defeat system font scaling
- [ ] Raise 6 px credits/thanks text to a 10 px floor
- [ ] Fix contrast — `white @ 0.4` on `#0D0D0D` ≈ **3.4:1**, below WCAG AA 4.5:1
- [ ] Honour `MediaQuery.disableAnimations` (photosensitivity — continuous glitch/scan-line)
- [ ] Semantic label for the game canvas
- [ ] On-screen d-pad as a swipe alternative (see [T-16](#t-16--gameplay-depth))

**Files:** all UI files

---

### T-13 — Clean up build configuration
**Status:** ❌ Not started · **Effort:** 2 h
**Marker:** `android/app/build.gradle.kts:25` (stale)

- [ ] Delete the stale `TODO: Specify your own unique Application ID` — it *is* set
- [ ] Pin `compileSdk` / `minSdk` / `targetSdk` explicitly (currently inherited from the Flutter SDK, so a Flutter upgrade silently changes `targetSdk`)
- [ ] Fix the iOS test bundle id — still `com.example.retroSnakeApp.RunnerTests`
- [ ] Set `DEVELOPMENT_TEAM` for iOS distribution
- [ ] Align app names: Android `Retro Snake` vs. iOS `Retro Snake App`
- [ ] Consider enabling R8 (`isMinifyEnabled`) — no reflection-based serialization exists, so risk is low

**Files:** `android/app/build.gradle.kts`, `ios/Runner.xcodeproj/project.pbxproj`, `ios/Runner/Info.plist`

---

### T-14 — Remove unused dependencies
**Status:** ❌ Not started · **Effort:** 15 min

`package_info_plus ^5.0.0` and `cupertino_icons ^1.0.8` are declared but
**never imported** anywhere in `lib/`. Removing them drops native plugin
registration across six platforms for no functional loss.

- [ ] Remove both from `pubspec.yaml`
- [ ] `flutter pub get`, verify analyze + tests + build

**Files:** `pubspec.yaml`

---

### T-15 — Resolve the orientation contradiction
**Status:** ❌ Not started · **Effort:** 1 h

`main.dart` locks portrait; `ios/Runner/Info.plist` declares landscape support.
The Dart lock wins, making `StartScreen._buildLandscapeLayout()` (~45 lines)
dead code on mobile.

- [ ] Decide: support landscape, or drop it
- [ ] If dropping: remove the landscape layout and narrow `Info.plist`
- [ ] If supporting: relax the lock and verify the game grid in landscape

**Files:** `lib/main.dart`, `lib/ui/start_screen.dart`, `ios/Runner/Info.plist`

---

## P3 — Nice to Have

### T-16 — Gameplay depth
**Status:** ❌ Not started · **Effort:** 3–5 days

From `README.md` *"Fitur Mendatang"* plus audit findings:

- [ ] Progressive speed — `_gameDuration` is a fixed 200 ms constant, so the game never gets harder
- [ ] Local top-10 leaderboard (the HIGH SCORES dialog shows one entry + *"coming soon"*)
- [ ] On-screen d-pad (also serves [T-12](#t-12--accessibility-pass))
- [ ] Input queue depth > 1 — a fast double-turn inside one 200 ms tick currently loses the first input
- [ ] Pause overlay — only the button label changes today

---

### T-17 — Localization
**Status:** ❌ Not started · **Effort:** 1–2 days

No `flutter_localizations`, no `intl`. UI copy mixes English and Indonesian; the
swipe instruction is duplicated verbatim in `snake_game.dart` and
`start_screen.dart`.

- [ ] Add `flutter_localizations` + ARB files
- [ ] Extract all literals; de-duplicate the swipe string
- [ ] Pick a default locale and provide `en` + `id`

---

### T-18 — CI pipeline
**Status:** ❌ Not started · **Effort:** 3 h

No `.github/`, no pipeline of any kind. Every build and test run is manual.

- [ ] GitHub Actions: `flutter analyze --fatal-infos` + `flutter test`
- [ ] Add `gitleaks` secret scanning (see [T-01](#t-01--remediate-the-committed-keystore-password))
- [ ] Consider `very_good_analysis` for stricter lints

---

### T-19 — Review the diverged feature branch
**Status:** ❌ Not started · **Effort:** 1 h

`origin/feature/movement-button` (head `cc95fab`) is unmerged and contains
`d155fa9 refactor: Remove flutter_screenutil and SnakePainter insets…`.

⚠️ **Do this before [T-10](#t-10--design-tokens-spacing-radius-typography) or
[T-16](#t-16--gameplay-depth)** — the branch overlaps both (sizing system,
movement buttons). Merging after a parallel refactor would conflict heavily.

- [ ] Diff against `main`; decide merge, cherry-pick, or abandon

---

### T-20 — Upgrade dependencies
**Status:** ❌ Not started · **Effort:** 4 h

`flutter pub outdated` reports **39 packages** with newer incompatible versions.

- [ ] `audioplayers` 5.2.1 → 6.8.1 (**major**, breaking API changes)
- [ ] `shared_preferences` 2.2.3 → 2.5.5
- [ ] `flutter_lints` 5.0.0 → 6.0.0
- [ ] Re-verify audio lifecycle behaviour after the audioplayers upgrade

---

## Task Summary

| Priority | Count | Est. effort |
|---|---|---|
| P0 — Blocking | 3 | ~3 h |
| P1 — Correctness & Product | 5 | ~3 days |
| P2 — Quality & Consistency | 7 | ~5 days |
| P3 — Nice to Have | 5 | ~9 days |
| **Total** | **20** | **~17 days** |

**Suggested order:** T-01 → T-03 → T-14 → T-19 → T-02 → T-04 → T-05 → T-09 →
T-06 → T-10 → T-11 → T-12 → T-13 → T-18 → remainder.

T-19 sits early deliberately: reviewing the diverged branch before starting
T-10 avoids a painful merge.

---

**Related:** [roadmap.md](./roadmap.md) ·
[implementation-progress.md](./implementation-progress.md) ·
[changelog.md](./changelog.md)
