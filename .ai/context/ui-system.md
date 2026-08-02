# UI System

## Table of Contents

- [Screen Inventory](#screen-inventory)
- [StartScreen](#startscreen)
- [SnakeGame](#snakegame)
- [GameOverScreen](#gameoverscreen)
- [Dialogs](#dialogs)
- [Custom Painters](#custom-painters)
- [State Representations](#state-representations)
- [Responsiveness](#responsiveness)
- [Accessibility](#accessibility)
- [Copy & Localization](#copy--localization)
- [Known Issues](#known-issues)

---

## Screen Inventory

| Screen | File | Lines | Type | Observer |
|---|---|---|---|---|
| `StartScreen` | `lib/ui/start_screen.dart` | 755 | `StatefulWidget` | ✅ `WidgetsBindingObserver` |
| `SnakeGame` | `lib/game/snake_game.dart` | 511 | `StatefulWidget` | ✅ `WidgetsBindingObserver` |
| `GameOverScreen` | `lib/ui/game_over_screen.dart` | 688 | `StatefulWidget` | ❌ |

All three are full-screen `Scaffold`s on `AppColors.background` (`#0D0D0D`).
There are no tabs, drawers, bottom navigation bars, app bars, bottom sheets, or
snackbars anywhere in the app.

## StartScreen

The main menu. Route `/`.

```
┌──────────────────────────────┐
│  ░░ animated scan lines ░░   │  ← ScanLinePainter (full-screen, behind)
│                              │
│         RETRO                │  ← glitch title, RGB-split layers
│         SNAKE                │
│                              │
│  A CLASSIC ARCADE EXPERIENCE │  ← subtitle, tertiary @ 80%
│                              │
│   ┌──────────────────────┐   │
│   │     START GAME       │   │  ← primary, pulse-scaled 0.8→1.0
│   └──────────────────────┘   │
│   ┌──────────────────────┐   │
│   │     HOW TO PLAY      │   │  ← tertiary
│   └──────────────────────┘   │
│   ┌──────────────────────┐   │
│   │     HIGH SCORES      │   │  ← secondary
│   └──────────────────────┘   │
│                              │
│   HIGH SCORE: 000420         │  ← only rendered if > 0
│   © 2025 RETRO SNAKE         │
│   Powered by Pengg           │
│                              │
│  ▓ glitch bars (transient) ▓ │  ← _buildGlitchOverlay, on top
└──────────────────────────────┘
```

**Composition** — a three-layer `Stack`:

1. `_buildScanLineEffect()` — animated CRT background.
2. `SafeArea` → `LayoutBuilder` → portrait or landscape layout.
3. `_buildGlitchOverlay()` — transient coloured bars.

**Menu construction** uses an untyped `List<Map<String, dynamic>>` with runtime
casts:

```dart
final buttons = [
  {'text': 'START GAME', 'color': AppColors.primary, 'onPressed': …, 'isPrimary': true},
  {'text': 'HOW TO PLAY', 'color': AppColors.tertiary, 'onPressed': …, 'isPrimary': false},
  {'text': 'HIGH SCORES', 'color': AppColors.secondary, 'onPressed': …, 'isPrimary': false},
];
// … buttonData['text'] as String, buttonData['onPressed'] as VoidCallback
```

⚠️ Stringly-typed with no compile-time safety. Should be a typed record or
small class — see [components.md](./components.md#retrobutton).

**Landscape layout exists but is unreachable on mobile.** `_buildLandscapeLayout()`
splits title/info left and buttons right at `flex: 5 / 4`. Because `main.dart`
locks portrait orientation, it only renders on desktop or web at a landscape
aspect ratio.

**START GAME** stops (does not dispose) the audio player before
`pushNamed(Routes.game)`, because this screen stays mounted underneath the game
route.

## SnakeGame

The game screen. Route `/game`.

```
┌──────────────────────────────┐
│ SCORE            HIGH SCORE  │  ← _buildHeader, 80.h
│ 000120               000420  │
│                              │
│ ┌──────────────────────────┐ │
│ │                          │ │
│ │   ▪▪▪▪                   │ │  ← CustomPaint + SnakePainter
│ │      ▪         ●         │ │     inside RepaintBoundary
│ │                          │ │
│ │                          │ │  border: primary @ 50%, 2.w
│ │                          │ │  radius: 8.r, glow shadow
│ └──────────────────────────┘ │
│                              │
│      ┌──────────────┐        │
│      │    PAUSE     │        │  ← _buildGameStateButton, 48h × 240w
│      └──────────────┘        │
│                              │
│  Geser layar ke atas/...     │  ← _buildSwipeInfo (Indonesian)
└──────────────────────────────┘
```

**Widget tree:**

```
KeyboardListener (focusNode, autofocus)
└─ Scaffold
   └─ SafeArea
      └─ LayoutBuilder            ← grid computed here; GameState created here ⚠️
         └─ Column
            ├─ _buildHeader()
            ├─ Padding → Center → Container (border + glow)
            │  └─ ClipRect → SizedBox → GestureDetector(onPanEnd)
            │     └─ RepaintBoundary → CustomPaint(SnakePainter)
            └─ Expanded → Column
               ├─ _buildGameStateButton()
               └─ _buildSwipeInfo()
```

**`_buildGameStateButton()` is status-driven** and always reserves 48 px so the
layout never jumps:

| Status | Renders |
|---|---|
| `playing` | `ElevatedButton` "PAUSE" (tertiary bg, black fg) |
| `paused` | `ElevatedButton` "RESUME" |
| `gameOver` / `win` | `SizedBox(height: 48)` — placeholder while the death animation plays |
| `menu` | `SizedBox(height: 48)` |

The button is wrapped in `Semantics(button: true, label: …)`.

⚠️ **Navigation is not driven from `build()`.** An earlier version scheduled
`_goToGameOver()` from a post-frame callback here, which fired one frame after
death and suppressed the crash sound and glitch animation. Navigation now lives
solely in `_endGame()` — see
[business-rules.md](./business-rules.md#end-of-game-sequence).

## GameOverScreen

Route `/game-over`.

```
┌──────────────────────────────┐
│  ░ static scan lines ░       │
│                              │
│         GAME                 │  ← red, or "YOU WIN" in gold
│         OVER                 │
│                              │
│  ┌────────────────────────┐  │
│  │     FINAL SCORE        │  │
│  │       000120           │  │  ← primary, bordered box
│  │                        │  │     radius 8, glow
│  │     HIGH SCORE         │  │
│  │       000420           │  │  ← secondary
│  └────────────────────────┘  │
│                              │
│   ★ NEW HIGH SCORE! ★        │  ← gold, pulse-scaled, conditional
│                              │
│   ┌──────────────────────┐   │
│   │     PLAY AGAIN       │   │  ← primary, pulse-scaled
│   └──────────────────────┘   │
│   ┌──────────────────────┐   │
│   │    MAIN MENU (7)     │   │  ← tertiary, live countdown
│   └──────────────────────┘   │
│                              │
│   Practice makes perfect!    │  ← fixed for the screen's lifetime
│   Thanks for playing!        │
└──────────────────────────────┘
```

**Two layout variants**, selected in `_buildResponsiveLayout()`:

```dart
if (screenHeight < 500 || screenWidth < 400) return _buildCompactLayout();
return _buildStandardLayout();
```

⚠️ `_buildCompactLayout()` implements "compact" by wrapping each section in
`Transform.scale(scale: 0.8–0.9)`. This scales **borders, blur radii, and glow
spreads** along with the content, producing subtly wrong stroke weights rather
than a genuine responsive layout.

The whole screen is wrapped in an `AnimatedBuilder` on `_fadeAnimation`
(1500 ms `Opacity` fade-in) inside a `Scrollbar` + `SingleChildScrollView`.

## Dialogs

Two `AlertDialog`s, both raised from `StartScreen`:

| Dialog | Title colour | Content |
|---|---|---|
| HOW TO PLAY | `tertiary` | Swipe + keyboard instructions, Indonesian |
| HIGH SCORES | `secondary` | `1. 000420` + *"More high scores coming soon!"* |

Both share an identical structure and each **re-derives the same four font
sizes locally**:

```dart
final dialogTitleSize   = (buttonFontSize * 1.1).clamp(12.0, 20.0);
final dialogContentSize = (buttonFontSize * 0.9).clamp(10.0, 16.0);
final dialogSubtextSize = (buttonFontSize * 0.7).clamp(8.0, 12.0);
final dialogButtonSize  = (buttonFontSize * 0.8).clamp(10.0, 14.0);
```

⚠️ ~250 lines of near-duplicate code that should be one `RetroDialog` widget —
roadmap item 13.

A third dialog, `_showSettingsDialog`, rendered hardcoded text (`Sound: ON /
Difficulty: NORMAL / Controls: ARROWS`) that reflected **no real state**, and was
unreachable because the menu never rendered a SETTINGS button. It has been
deleted. Real settings are roadmap item 14.

## Custom Painters

| Painter | File | `shouldRepaint` | Purpose |
|---|---|---|---|
| `SnakePainter` | `snake_painter.dart` | Value-snapshot comparison | Board, grid, food, snake, death glitch |
| `ScanLinePainter` | `start_screen.dart` | `oldDelegate.progress != progress` | Animated CRT line + static lines |
| `StaticScanLinePainter` | `game_over_screen.dart` | `false` | Static scan lines only |

**`SnakePainter` draw order** (`paint()`):

1. `canvas.clipRect` with a 4 px inset.
2. `_drawBackground` — radial gradient `#0D0D0D` → `#050505`.
3. `_drawGrid` — surface @ 15%, 0.3 px strokes.
4. `_drawFood` — secondary circle, blurred glow (12 σ), border, white highlight.
5. `_drawSnake` — head then body.
6. `_drawGlitchEffect` — only when `status == gameOver`.

Head vs. body differ deliberately:

| Part | Colour | Glow | Radius | Extra |
|---|---|---|---|---|
| Head | `primary` gradient | 6 σ @ 60% | 2 | Two eyes in background colour |
| Body | `tertiary` gradient | 3 σ @ 30%×opacity | 1 | Opacity fades `1.0 → 0.5` toward the tail |

`_drawGlitchEffect` uses `Random(42)` — a **fixed seed**, so the death glitch is
identical every time, which keeps it stable across repaints.

⚠️ `ScanLinePainter` and `StaticScanLinePainter` are near-duplicates in
different files. They shared the same class name until recently.

## State Representations

| State | Handled? | How |
|---|---|---|
| Loading | ❌ **Absent** | `SharedPreferences` reads are async; the UI renders `000000` until they land. No spinner or skeleton |
| Empty | ⚠️ Partial | `StartScreen` hides the high-score line when `0`. The HIGH SCORES dialog always shows one row even when unset |
| Error | ❌ **Absent** | Audio failures are caught and `debugPrint`ed only. Nothing is ever surfaced to the user |
| Success feedback | ⚠️ Partial | ★ NEW HIGH SCORE ★ banner + eat sound. No feedback on pause, or on returning to the menu |
| Paused | ⚠️ Weak | Only the button label changes. No overlay, no dimming |
| Offline | N/A | App is fully offline |

## Responsiveness

**Three competing sizing systems coexist.** This is the biggest consistency
problem in the UI layer — see
[design-principles.md](./design-principles.md#the-three-sizing-systems).

| System | Where | Example |
|---|---|---|
| `flutter_screenutil` | `main.dart`, `snake_game.dart` | `16.w`, `12.sp`, `8.r` |
| MediaQuery ratio getters | `start_screen.dart` | `screenWidth * 0.08` |
| Hardcoded breakpoints | `game_over_screen.dart`, `retro_button.dart` | `screenWidth < 400 ? 32.0 : 36.0` |

`StartScreen` defines its own breakpoints:

| Getter | Rule |
|---|---|
| `isSmallScreen` | `width < 400` |
| `isMediumScreen` | `400 ≤ width < 800` |
| `isLargeScreen` | `width ≥ 800` |
| `isLandscape` | `orientation == landscape` |

`FittedBox(fit: BoxFit.scaleDown)` is used in ~15 places as an overflow guard.

## Accessibility

Current state — **partially addressed**:

| Concern | Status |
|---|---|
| Touch targets | ✅ `RetroButton` enforces `minHeight: 48`; pause button is 48×240 |
| Screen-reader labels | ⚠️ Partial. `RetroButton` has `Semantics(button: true, label: text)`; score columns have `Semantics(label: '$label $value', excludeSemantics: true)`; the pause button is labelled. **The game canvas itself is unlabelled** |
| Font scaling | ❌ Broken. ~15 `FittedBox(scaleDown)` wrappers actively defeat the user's system text-size setting |
| Minimum font size | ❌ `creditsFontSize` clamps to **6.0 px**, `thanksFontSize` to **6.0 px** |
| Colour contrast | ⚠️ `Colors.white.withValues(alpha: 0.4)` on `#0D0D0D` ≈ **3.4:1**, below WCAG AA 4.5:1 — and it is used at 6–8 px |
| Reduced motion | ❌ No `MediaQuery.disableAnimations` check. Continuous glitch/scan-line/pulse with no opt-out (photosensitivity concern) |
| Alternative input | ⚠️ Swipe is the only touch control. No on-screen d-pad. Keyboard arrows are desktop-only |
| Keyboard navigation | ⚠️ Arrows and Space are captured in-game; menu buttons rely on default `InkWell` focus |

## Copy & Localization

**No localization framework.** `flutter_localizations` and `intl` are not
dependencies; every string is a hardcoded literal.

⚠️ **The UI mixes Indonesian and English**, sometimes within one screen:

| Location | Language |
|---|---|
| All titles, buttons, labels | English (`START GAME`, `FINAL SCORE`) |
| `_buildSwipeInfo()` in `snake_game.dart` | **Indonesian** |
| HOW TO PLAY dialog body | **Indonesian** |
| Motivational texts | English |
| `README.md`, `PRIVACY_POLICY.md` | Indonesian |

The swipe instruction text is **duplicated verbatim** in two files:

```
"Geser layar ke atas/bawah/kiri/kanan untuk mengontrol ular.
 Makan makanan, hindari tabrakan dinding dan tubuh sendiri."
```

Present in both `snake_game.dart` (`_buildSwipeInfo`) and `start_screen.dart`
(HOW TO PLAY dialog). Roadmap item 17.

## Known Issues

| # | Issue | Severity |
|---|---|---|
| 1 | No loading or error states anywhere | Medium |
| 2 | Font scaling defeated by `FittedBox`; 6 px text exists | **High (a11y)** |
| 3 | Dim text below WCAG AA contrast | Medium |
| 4 | No reduced-motion support | Medium |
| 5 | Mixed-language UI copy, duplicated string | Medium |
| 6 | ~250 lines of duplicated dialog code | Medium |
| 7 | Two near-identical scan-line painters | Low |
| 8 | `Transform.scale` "compact" layout distorts strokes | Low |
| 9 | Menu built from untyped `List<Map<String, dynamic>>` | Low |
| 10 | Landscape layout unreachable on mobile (portrait lock) | Low |
| 11 | Pause has no visual overlay | Low |
| 12 | Game canvas has no semantic label | Medium (a11y) |

---

**Related:** [design-principles.md](./design-principles.md) ·
[components.md](./components.md) · [navigation.md](./navigation.md) ·
[business-rules.md](./business-rules.md)
