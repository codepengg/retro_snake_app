# Project Context

> Source of truth: the codebase at `retro_snake_app`, package `retro_snake`, version `1.2.0+6`.
> Every statement below is derived from files in this repository.

## Table of Contents

- [Purpose](#purpose)
- [Business Domain](#business-domain)
- [Target Users](#target-users)
- [Supported Platforms](#supported-platforms)
- [Architecture Overview](#architecture-overview)
- [Technology Stack](#technology-stack)
- [Dependencies](#dependencies)
- [Folder Structure](#folder-structure)
- [Naming Conventions](#naming-conventions)
- [Coding Standards](#coding-standards)
- [External Services](#external-services)
- [Environment Strategy](#environment-strategy)
- [What This App Does NOT Have](#what-this-app-does-not-have)

---

## Purpose

A single-player, fully offline **Snake** arcade game with a retro neon / CRT
aesthetic, built in Flutter. The player steers a snake around a fixed grid,
eats food to grow and score, and dies on contact with a wall or their own body.

There is no backend, no account, and no multiplayer. The entire product is the
game loop plus three screens.

## Business Domain

Casual mobile gaming. The only persisted domain concept is a **single high
score** (`SharedPreferences` key `high_score`). There are no users, sessions,
purchases, or server-side entities.

## Target Users

Inferred from the code and `README.md` — **not stated explicitly anywhere**:

| Signal | Source |
|---|---|
| Casual/nostalgia players | Retro neon theme, `PressStart2P` arcade font |
| Indonesian-speaking primary audience | In-game copy and all docs are in Indonesian |
| Mobile-first, desktop-capable | Portrait lock in `main.dart`; keyboard arrows + Spacebar handled in `snake_game.dart` |

## Supported Platforms

| Platform | Directory present | Notes |
|---|---|---|
| Android | `android/` | Primary. Signing configured, `applicationId` `dev.pengg.retro_snake_app` |
| iOS | `ios/` | Bundle id `dev.pengg.retroSnakeApp`. **Bundle id style differs from Android** |
| Web | `web/` | Default Flutter scaffold, unmodified |
| macOS | `macos/` | Default Flutter scaffold |
| Linux | `linux/` | Default Flutter scaffold |
| Windows | `windows/` | Default Flutter scaffold |

`main.dart` calls `SystemChrome.setPreferredOrientations([portraitUp,
portraitDown])` unconditionally, so the app is portrait-locked on every
platform that honours it — even though `ios/Runner/Info.plist` declares landscape
support. Note that `start_screen.dart` still contains a full landscape layout
(`_buildLandscapeLayout`) which is therefore unreachable on mobile.

## Architecture Overview

**Layered-by-type, no formal architecture pattern.** See
[app-architecture.md](./app-architecture.md) for the full analysis and
[adr-001](../decisions/adr-001.md) for the decision record.

```
UI widgets (StatefulWidget)  ──owns──>  GameState (plain Dart class)
        │                                      │
        └──renders via──> SnakePainter ────────┘
```

Business logic lives in one dependency-free class, `GameState`. Everything else
is Flutter widgets. There is no repository layer, no service layer, no use
cases, and no dependency injection.

## Technology Stack

| Concern | Choice | Where |
|---|---|---|
| Framework | Flutter, Dart SDK `^3.9.0` | `pubspec.yaml` |
| Toolchain in use | Flutter 3.35.1 (via fvm) | `/Users/pengg/fvm/versions/3.35.1` |
| Rendering | `CustomPainter` on `Canvas` | `snake_painter.dart` |
| State | `setState` + `Timer.periodic` | `snake_game.dart` |
| Persistence | `shared_preferences` | 3 call sites |
| Audio | `audioplayers` | `snake_game.dart`, `start_screen.dart` |
| Responsive sizing | `flutter_screenutil` | `main.dart`, `snake_game.dart` |
| Lints | `flutter_lints ^5.0.0` | `analysis_options.yaml` |
| Android build | AGP 8.9.1, Kotlin 2.1.0, Java 11 | `android/settings.gradle.kts` |

## Dependencies

| Package | Version | Actually used? | Used in |
|---|---|---|---|
| `audioplayers` | `^5.0.0` | ✅ | `snake_game.dart`, `start_screen.dart` |
| `shared_preferences` | `^2.2.2` | ✅ | `snake_game.dart`, `start_screen.dart`, `game_over_screen.dart` |
| `flutter_screenutil` | `^5.9.0` | ✅ | `main.dart`, `snake_game.dart` |
| `package_info_plus` | `^5.0.0` | ❌ **unused** | no import anywhere in `lib/` |
| `cupertino_icons` | `^1.0.8` | ❌ **unused** | no import anywhere in `lib/` |
| `flutter_lints` (dev) | `^5.0.0` | ✅ | `analysis_options.yaml` |

`flutter pub outdated` reports **39 packages with newer incompatible versions**,
including `audioplayers` 5.2.1 → 6.8.1 and `package_info_plus` 5.0.1 → 10.2.1.

## Folder Structure

```
lib/
├── main.dart                  # Entry point, MaterialApp, theme, Routes
├── game/
│   ├── game_state.dart        # Pure domain logic (no Flutter imports except none)
│   ├── snake_game.dart        # Game screen: loop, input, audio, lifecycle
│   └── snake_painter.dart     # Canvas rendering of board/snake/food/glitch
└── ui/
    ├── app_colors.dart        # Colour tokens
    ├── start_screen.dart      # Main menu + CRT effects + dialogs
    ├── game_over_screen.dart  # Score, high score, countdown, actions
    └── common/
        └── retro_button.dart  # The only extracted reusable widget

test/
├── game_state_test.dart       # Unit tests for domain logic
└── widget_test.dart           # Widget tests for app + game over screen

assets/
├── fonts/PressStart2P.ttf     # Registered under flutter: fonts:
└── sounds/*.mp3               # 4 clips, 96 kbps mono
```

Grouping is **by technical type** (`game/`, `ui/`), not by feature. At this size
that is coherent; see [roadmap.md](../planning/roadmap.md) for the
feature-first proposal.

## Naming Conventions

Observed and consistently applied:

| Element | Convention | Example |
|---|---|---|
| Files | `snake_case.dart` | `game_over_screen.dart` |
| Classes | `UpperCamelCase` | `SnakePainter`, `RetroButton` |
| Private state classes | `_UpperCamelCase` | `_GameOverScreenState` |
| Private members | `_leadingUnderscore` | `_gameState`, `_playEatSound` |
| Private file-level consts | `_kLowerCamelCase` | `_kMotivationalTexts`, `_kGlitchColors` |
| Public consts | `kLowerCamelCase` | `kRetroFontFamily` |
| Build helpers | `_buildX()` returning `Widget` | `_buildHeader`, `_buildScoreDisplay` |

**Language is mixed.** Doc comments and inline comments are partly Indonesian
(`/// Kelas untuk mengelola state dan logic game Snake`) and partly English.
User-facing copy is also mixed — see [ui-system.md](./ui-system.md).

## Coding Standards

Enforced by `analysis_options.yaml`, which includes `package:flutter_lints/flutter.yaml`
with **no rule customisations** (the `rules:` block contains only commented-out
examples).

Current status: `flutter analyze` → **No issues found**.

Conventions visible in the code but not machine-enforced:

- `_buildX()` decomposition inside large `State` classes rather than extracted widgets.
- Cascade notation for object setup: `GameState(...)..initializeGame()..setHighScore(x)`.
- Dart 3 exhaustive `switch` expressions in `GameState.update()` and
  `_handleKeyboardEvent`.
- `withValues(alpha:)` — the deprecated `withOpacity` has been fully removed.

## External Services

**None.** There is no analytics SDK, no crash reporting, no push provider, no
ads SDK, and no remote config.

`PRIVACY_POLICY.md` §4 states the app *"dapat menampilkan iklan atau menggunakan
layanan analitik pihak ketiga"* (may display ads or use third-party analytics).
**No such integration exists in the code.** The policy describes an intent, not
the implementation.

## Environment Strategy

**There is none.** No flavors, no schemes beyond the default, no `--dart-define`
usage, no environment config classes.

| Artifact | Status |
|---|---|
| Android product flavors | 0 declared in `android/app/build.gradle.kts` |
| iOS schemes | Only `Runner.xcscheme` |
| `.env` file | Present at repo root, **contains a keystore password, and is tracked in git** — see `SECURITY_REMEDIATION.md` |
| Build-time config | None; `.env` is **not** read by Gradle or Dart |

The only build-type distinction is Android `debug` / `profile` / `release`, whose
manifests differ solely by the `INTERNET` permission that Flutter's tooling
requires for hot reload.

## What This App Does NOT Have

Documented explicitly so future contributors do not search for absent layers.
Each was verified by grepping `pubspec.yaml` and `lib/`.

| Layer | Status |
|---|---|
| Networking / HTTP client | ❌ Not implemented. No `http`, `dio`, or `Uri.parse` in `lib/` |
| REST / GraphQL API | ❌ None |
| Authentication | ❌ None. No login, no tokens, no sessions |
| Database (SQLite/Hive/Drift/Room) | ❌ None |
| Secure storage / Keychain | ❌ None |
| Dependency injection | ❌ None. Dependencies constructed inline in widgets |
| Push notifications | ❌ None. No Firebase, no local notifications |
| Deep links / App Links | ❌ None. Manifest has only `MAIN`/`LAUNCHER` |
| Runtime permissions | ❌ None requested. Release manifest declares zero permissions |
| Background processing | ❌ None. Timers are foreground-only and paused on background |
| Camera / GPS / Bluetooth / NFC / Biometrics | ❌ None |
| Localization (`intl`, ARB) | ❌ None. Strings are hardcoded inline |
| Offline sync | ❌ N/A — the app is 100% offline by design |
| CI/CD | ❌ No `.github/`, no pipeline config of any kind |
| Crash reporting | ❌ None |

---

**Related:** [app-architecture.md](./app-architecture.md) ·
[navigation.md](./navigation.md) · [state-management.md](./state-management.md) ·
[platform-services.md](./platform-services.md) · [release-process.md](./release-process.md)
