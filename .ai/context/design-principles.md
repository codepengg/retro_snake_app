# Design Principles

> Inferred from the implementation. This app has **no written design system** —
> the principles below are reverse-engineered from consistent patterns in the
> code, and the inconsistencies are called out as such.

## Table of Contents

- [Design Philosophy](#design-philosophy)
- [Colour Palette](#colour-palette)
- [Colour Semantics](#colour-semantics)
- [Typography](#typography)
- [The Three Sizing Systems](#the-three-sizing-systems)
- [Spacing](#spacing)
- [Shape & Elevation](#shape--elevation)
- [The Glow Formula](#the-glow-formula)
- [Animation](#animation)
- [Interaction Patterns](#interaction-patterns)
- [Consistency Rules](#consistency-rules)
- [Gaps](#gaps)

---

## Design Philosophy

**Retro neon CRT arcade.** Every visual decision serves the illusion of a 1980s
cabinet monitor:

1. **Near-black canvas.** `#0D0D0D`, never pure black — a real CRT glows faintly.
2. **Saturated neon on dark.** High-chroma greens, purples, and cyans at full
   saturation.
3. **Everything glows.** Neon elements carry a matching blurred shadow. This is
   the single most consistent rule in the codebase.
4. **Outlined, not filled.** Buttons and containers are 2 px borders over
   transparency; fills are reserved for emphasis.
5. **Simulated CRT artefacts.** Scan lines, RGB-split glitch, and jitter are
   permanent ambience, not error states.
6. **Pixel typography.** `PressStart2P` everywhere.
7. **Monospaced numerals.** Scores are zero-padded to six digits
   (`padLeft(6, '0')`) so they never reflow.

## Colour Palette

Defined once in `lib/ui/app_colors.dart` — the **only** proper design-token file
in the project.

```dart
class AppColors {
  static const Color background = Color(0xFF0D0D0D);
  static const Color surface    = Color(0xFF1A1A1A);

  static const Color primary    = Color(0xFF00FF41); // Retro Green
  static const Color secondary  = Color(0xFFBF00FF); // Purple
  static const Color tertiary   = Color(0xFF00BFFF); // Blue
  static const Color accent     = Color(0xFFFFD700); // Gold

  static const Color text       = Colors.white;
  static const Color textDim    = Color(0xB3FFFFFF); // ~70% opacity

  static const Color danger     = Colors.red;
}
```

| Token | Hex | Role |
|---|---|---|
| `background` | `#0D0D0D` | Scaffold on all screens |
| `surface` | `#1A1A1A` | Dialog backgrounds, grid lines |
| `primary` | `#00FF41` | Snake head, score, START GAME, PLAY AGAIN, borders |
| `secondary` | `#BF00FF` | Food, high score, HIGH SCORES button |
| `tertiary` | `#00BFFF` | Snake body, subtitle, PAUSE, HOW TO PLAY, MAIN MENU |
| `accent` | `#FFD700` | ★ NEW HIGH SCORE ★, YOU WIN title |
| `danger` | `Colors.red` | GAME OVER title, death glitch |
| `text` / `textDim` | white / white @ 70% | Body copy |

⚠️ `text` and `textDim` are **barely used**. Most widgets write
`Colors.white.withValues(alpha: 0.4)` or `0.6` inline instead of referencing
the tokens, so the dim-text ramp is undefined and inconsistent.

## Colour Semantics

The palette is applied with a consistent — though undocumented — meaning:

```mermaid
graph LR
    P["primary #00FF41<br/>the player"] --> P1[snake head]
    P --> P2[current score]
    P --> P3[primary actions]
    P --> P4[container borders]

    S["secondary #BF00FF<br/>the goal / the record"] --> S1[food]
    S --> S2[high score]

    T["tertiary #00BFFF<br/>the body / secondary actions"] --> T1[snake body]
    T --> T2[PAUSE · MAIN MENU · HOW TO PLAY]

    A["accent #FFD700<br/>celebration"] --> A1[NEW HIGH SCORE]
    A --> A2[YOU WIN]

    D["danger red<br/>failure"] --> D1[GAME OVER]
    D --> D2[death glitch]

    style P fill:#00FF41,color:#000
    style S fill:#BF00FF,color:#fff
    style T fill:#00BFFF,color:#000
    style A fill:#FFD700,color:#000
    style D fill:#FF0000,color:#fff
```

**Rule:** *green is you, purple is what you want, blue is what you drag behind
you, gold is triumph, red is death.* Follow it when adding UI.

## Typography

One family, no scale.

| Property | Value |
|---|---|
| Family | `PressStart2P` (bundled, `assets/fonts/PressStart2P.ttf`) |
| Fallback | `monospace` via `ThemeData.fontFamilyFallback` |
| Weight | `FontWeight.normal` — the face has one weight; `bold` requests synthesise poorly |
| Registration | `pubspec.yaml` → `flutter: fonts:` |
| Theme wiring | `ThemeData(fontFamily: kRetroFontFamily, fontFamilyFallback: [kFallbackFontFamily])` |

**The font is now applied globally through the theme.** Previously the family
was declared but the `fonts:` block in `pubspec.yaml` was commented out, so the
~35 inline `fontFamily: 'PressStart2P'` references silently fell back to the
platform sans-serif — the app's entire typographic identity was missing.

⚠️ **There is no type scale.** No `TextTheme` roles (`displayLarge`,
`bodyMedium`, …) are used by any widget. Sizes are derived ad hoc per site:

```dart
// start_screen.dart — ratio of screen width
double get titleFontSize => isSmallScreen ? screenWidth * 0.08 : …;
final dialogTitleSize = (buttonFontSize * 1.1).clamp(12.0, 20.0);

// game_over_screen.dart — hardcoded breakpoints
final fontSize = screenWidth < 400 ? 32.0 : (screenWidth < 600 ? 36.0 : 42.0);

// snake_game.dart — screenutil
fontSize: 12.sp
```

Observed sizes span **6.0 px to 64.0 px** with no rhythm. Roughly 20 inline
`fontFamily: 'PressStart2P'` declarations remain; they are now redundant (the
theme sets it) and should be deleted with the type-scale work — roadmap item 12.

**Proposed scale** (not yet implemented):

| Role | Size | Use |
|---|---|---|
| `display` | 32–48 | RETRO SNAKE, GAME OVER |
| `headline` | 20–24 | Dialog titles, final score |
| `title` | 16 | Score values |
| `label` | 12 | Buttons, SCORE / HIGH SCORE labels |
| `body` | 10 | Instructions |
| `caption` | 10 (floor) | Credits — **currently 6** |

## The Three Sizing Systems

The central inconsistency of the UI layer. All three are live simultaneously:

| # | System | Files | Syntax |
|---|---|---|---|
| 1 | `flutter_screenutil` | `main.dart`, `snake_game.dart` | `16.w`, `12.sp`, `8.r`, `10.h` |
| 2 | MediaQuery ratios | `start_screen.dart` | `screenWidth * 0.08`, `safeAreaHeight * 0.03` |
| 3 | Hardcoded + breakpoints | `game_over_screen.dart`, `retro_button.dart` | `screenWidth < 400 ? 32.0 : 36.0` |

`ScreenUtilInit` declares `designSize: Size(400, 800)`, so screenutil units are
relative to a 400×800 reference device.

**Recommendation:** pick **one**. Given that two of three screens do not use
screenutil, and that `MediaQuery`-based sizing needs no dependency, removing
`flutter_screenutil` in favour of an explicit token system is the cheaper
convergence. Roadmap item 12; see also
[adr-002](../decisions/adr-002.md).

## Spacing

**No spacing scale exists.** Observed values, gathered across `lib/`:

`4, 6, 8, 10, 12, 15, 16, 20, 24, 32` — plus computed forms
`verticalSpacing * 1.5`, `verticalSpacing * 3`, `screenHeight * 0.05`,
`safeAreaHeight * 0.03`, `buttonSpacing`.

`15` appears only in `game_over_screen.dart`'s compact layout and breaks any
4- or 8-point rhythm.

**Proposed scale** (not yet implemented) — an 8-point base with a 4 half-step:

| Token | Value |
|---|---|
| `xs` | 4 |
| `sm` | 8 |
| `md` | 16 |
| `lg` | 24 |
| `xl` | 32 |
| `xxl` | 48 |

## Shape & Elevation

| Element | Radius | Border | Shadow |
|---|---|---|---|
| `RetroButton` | 4 | 2 px, token colour | `blurRadius: 10` @ 30% |
| Game board container | `8.r` | `2.w`, primary @ 50% | `blurRadius: 10` @ 10% |
| Score box (game over) | 8 | 2 px, primary @ 50% | `blurRadius: 15` @ 20% |
| ★ high-score badge | 4 | 2 px, accent | `blurRadius: 20` @ 50% |
| Snake head (canvas) | 2 | — | mask blur 6 @ 60% |
| Snake body (canvas) | 1 | — | mask blur 3 @ 30% |

**Emergent rule:** radius scales with element size — `1` (body) → `2` (head) →
`4` (buttons/badges) → `8` (containers). No `AppRadius` token file exists;
values are inline. Roadmap item 12.

Material `elevation` is never used. **All depth is neon glow**, which is
correct for the aesthetic — a CRT has no drop shadows.

## The Glow Formula

The most consistently applied rule in the codebase. Every neon element pairs a
stroke or fill with a blurred shadow **of the same hue**:

```dart
// Widget layer — BoxShadow
boxShadow: [
  BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 10),
]

// Canvas layer — MaskFilter
final Paint glowPaint = Paint()
  ..color = AppColors.primary.withValues(alpha: 0.6)
  ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
```

Glow intensity encodes importance:

| Element | Alpha | Blur |
|---|---|---|
| ★ NEW HIGH SCORE | 0.50 | 20 |
| Score box | 0.20 | 15 |
| Buttons | 0.30 | 10 |
| Game board | 0.10 | 10 |
| Food | 0.70 | 12 |
| Snake head | 0.60 | 6 |
| Snake body | 0.30 × fade | 3 |

**When adding a neon element, give it a matching glow.** Omitting it is the
fastest way to make new UI look foreign.

## Animation

| Effect | Duration | Curve | Mode |
|---|---|---|---|
| Button pulse | 2 s | `easeInOut` | `repeat(reverse: true)`, scale 0.8→1.0 (menu) / 0.9→1.0 (game over) |
| Scan line sweep | 3 s | `linear` | `repeat()`, `-0.1 → 1.1` |
| Glitch (menu) | 150 ms | `easeInOut` | Triggered every 4 s at 70% probability |
| Glitch (game over) | 100 ms | `easeInOut` | Triggered every 3 s at 80% probability |
| Glitch (death) | 100 ms | `easeInOut` | `repeat(reverse: true)` for 2 s |
| Fade-in (game over) | 1500 ms | `easeIn` | One-shot |
| Game tick | 200 ms | — | Discrete; **no interpolation between cells** |

**The snake moves in discrete cell jumps.** There is no tweening between grid
positions — deliberate, and period-correct for the aesthetic.

**Randomness rule:** random geometry is generated **once in `initState`** and
stored in `late final` fields, never re-rolled in `build()` or an
`AnimatedBuilder`. Violating this caused the motivational message to reshuffle
once per second. There is a regression test for it. See
[state-management.md](./state-management.md#randomness-must-not-live-in-build).

The death glitch uses a fixed `Random(42)` seed so the effect is stable across
repaints.

## Interaction Patterns

| Pattern | Implementation |
|---|---|
| Primary action emphasis | Pulse animation, not fill or size |
| Button feedback | `InkWell` with `splashColor` @ 20%, `highlightColor` @ 10% of the button's own colour |
| Directional input | Swipe (velocity ≥ 50 px/s, dominant axis) or arrow keys |
| Pause | Dedicated button, or Spacebar |
| Dismissal | Explicit `CLOSE` button — dialogs are not barrier-dismissible by design decision, though `barrierDismissible` is left at its default `true` |
| Destructive actions | None exist |
| Confirmation | None — including on abandoning a run via back |

⚠️ **Button hierarchy is encoded by colour + pulse only.** All three menu
buttons are visually identical outlined boxes; only hue and the pulse
distinguish the primary. A filled primary would read faster.

## Consistency Rules

Follow these when adding UI. Each is derived from an actual pattern in the code:

1. **Colours come from `AppColors`.** Never a raw `Color(0x…)` in a widget.
2. **Every neon element gets a matching glow.** See
   [the glow formula](#the-glow-formula).
3. **Numbers are zero-padded to 6 digits.** `value.toString().padLeft(6, '0')`.
4. **`FontWeight.normal`.** The pixel face has one weight.
5. **Random geometry is computed in `initState`, never in `build`.**
6. **Use `withValues(alpha:)`, never `withOpacity`.** The deprecated API has
   been fully removed; do not reintroduce it.
7. **Interactive elements are ≥ 48 px tall.**
8. **Follow the colour semantics** in [Colour Semantics](#colour-semantics).
9. **Reserve layout space for state changes** — see `_buildGameStateButton`,
   which always returns a 48 px box so the layout never jumps.

## Gaps

| Gap | Impact | Roadmap |
|---|---|---|
| No spacing scale | Inconsistent rhythm across screens | 12 |
| No type scale; `TextTheme` unused | Ad-hoc sizes 6–64 px | 12 |
| No radius tokens | Values inline | 12 |
| Three sizing systems in parallel | Divergent behaviour per screen | 12 |
| `textDim` token bypassed by inline alphas | Undefined dim ramp | 12 |
| No dark/light variants | N/A — permanently dark by design | — |
| No motion-reduction path | Accessibility risk | 15 |
| 6 px minimum font size | Illegible; below any a11y floor | 15 |

---

**Related:** [ui-system.md](./ui-system.md) · [components.md](./components.md) ·
[adr-002](../decisions/adr-002.md) · [roadmap.md](../planning/roadmap.md)
