# Roadmap

> Sequencing and strategy. Individual work items live in [tasks.md](./tasks.md);
> current state in [implementation-progress.md](./implementation-progress.md).

## Table of Contents

- [Guiding Principles](#guiding-principles)
- [Phase Overview](#phase-overview)
- [Phase 0 — Ship-Blockers](#phase-0--ship-blockers)
- [Phase 1 — Product Gaps](#phase-1--product-gaps)
- [Phase 2 — Foundations](#phase-2--foundations)
- [Phase 3 — Design System](#phase-3--design-system)
- [Phase 4 — Depth](#phase-4--depth)
- [Dependency Graph](#dependency-graph)
- [Effort & Impact](#effort--impact)
- [Explicitly Out of Scope](#explicitly-out-of-scope)

---

## Guiding Principles

Derived from the constraints this codebase actually has:

1. **Protect the one clean boundary.** `GameState` has zero Flutter imports.
   Every refactor must preserve that — it is what makes the domain testable.
2. **Security and store-blockers before features.** A committed keystore
   password and a default launcher icon block release regardless of feature
   work.
3. **Fix what users feel before what engineers feel.** No mute control outranks
   the absence of a design token file.
4. **Do not refactor without tests.** The domain has 23; the game screen has
   zero. Enabling `SnakeGame` tests is part of the refactor, not a follow-up.
5. **Resolve the diverged branch early.** `origin/feature/movement-button`
   overlaps two planned phases. Deciding its fate first avoids a painful merge.
6. **Match effort to scale.** This is a 2,649-line offline game. Do not
   introduce Clean Architecture, a DI container, or a state-management package
   without a concrete need — see [adr-001](../decisions/adr-001.md).

---

## Phase Overview

```mermaid
gantt
    title Roadmap
    dateFormat X
    axisFormat %s

    section Phase 0 — Ship-Blockers
    Security remediation (T-01)      :p0a, 0, 2
    Privacy policy (T-03)            :p0b, 0, 1
    Launcher icon (T-02)             :p0c, 1, 2
    Remove unused deps (T-14)        :p0d, 0, 1
    Review diverged branch (T-19)    :p0e, 1, 2

    section Phase 1 — Product Gaps
    Mute + settings (T-04)           :p1a, 3, 3
    Stale high score (T-05)          :p1b, 4, 1
    Score repository (T-09)          :p1c, 3, 2

    section Phase 2 — Foundations
    GameState out of build (T-06)    :p2a, 7, 4
    Abandoned-run score (T-07)       :p2b, 11, 1
    Split god widgets                :p2c, 11, 3
    CI pipeline (T-18)               :p2d, 7, 1

    section Phase 3 — Design System
    Design tokens (T-10)             :p3a, 14, 3
    Extract components (T-11)        :p3b, 16, 3
    Accessibility (T-12)             :p3c, 18, 2

    section Phase 4 — Depth
    Gameplay depth (T-16)            :p4a, 21, 5
    Localization (T-17)              :p4b, 21, 2
    Dep upgrades (T-20)              :p4c, 24, 1
```

| Phase | Theme | Effort | Unlocks |
|---|---|---|---|
| 0 | Ship-blockers | ~1 day | Legal release |
| 1 | Product gaps | ~2 days | Store-quality UX |
| 2 | Foundations | ~5 days | Testable game screen |
| 3 | Design system | ~4 days | Consistent, accessible UI |
| 4 | Depth | ~6 days | Retention features |

---

## Phase 0 — Ship-Blockers

**Goal: the app can legally and credibly ship.** Nothing here is a feature.

| Task | Why now |
|---|---|
| [T-01](./tasks.md#t-01--remediate-the-committed-keystore-password) Security | A signing password sits in a public git history. Rotation closes it; the history purge is secondary |
| [T-03](./tasks.md#t-03--reconcile-the-privacy-policy-with-the-implementation) Privacy policy | Claims ads and analytics that do not exist. Play Data Safety mismatch |
| [T-02](./tasks.md#t-02--replace-the-default-launcher-icon) Launcher icon | Stock Flutter icon is a rejection risk on both stores |
| [T-14](./tasks.md#t-14--remove-unused-dependencies) Unused deps | 15 minutes; removes native plugin registration on six platforms |
| [T-19](./tasks.md#t-19--review-the-diverged-feature-branch) Diverged branch | **Sequencing gate** — it touches `flutter_screenutil` and movement buttons, overlapping Phases 3 and 4 |

**Exit criteria:** keystore rotated, `.env` untracked, real icon, honest privacy
policy, branch decision recorded, `flutter analyze` + `flutter test` green.

---

## Phase 1 — Product Gaps

**Goal: fix what a user notices in the first thirty seconds.**

### [T-04](./tasks.md#t-04--add-a-mute-control) — Mute control · **highest user impact**

The app auto-plays a looping track with no off switch. Building it properly
means introducing [T-09](./tasks.md#t-09--introduce-a-storage-repository)
(`ScoreRepository` / `SettingsRepository`) at the same time — which is the first
real abstraction over `SharedPreferences` and pays for itself immediately.

⚠️ The repository must preserve the **single-writer rule** for `high_score`; three
regression tests depend on it. See
[local-storage.md](../context/local-storage.md#single-writer-rule).

### [T-05](./tasks.md#t-05--fix-the-stale-high-score-on-the-menu) — Stale high score

`popUntil` returns to the existing `StartScreen`, so `initState` never re-runs
and the menu shows a stale value until relaunch. Cheap fix, visible payoff.

**Exit criteria:** sound can be muted and the preference persists; the menu
reflects a new high score immediately after a run.

---

## Phase 2 — Foundations

**Goal: make the game screen correct and testable.**

### [T-06](./tasks.md#t-06--move-gamestate-out-of-build) — `GameState` out of `build()` · **highest engineering leverage**

The single most valuable refactor in the codebase. It fixes a real bug (any
constraint change resets the run), removes the 5 Hz full-subtree rebuild, and —
critically — **makes `SnakeGame` testable**, which is the largest coverage gap.

Approach:

1. Compute grid dimensions once and own `GameState` in `initState`.
2. Make `GameState` a `ChangeNotifier`; keep its Flutter surface to that alone,
   or wrap it rather than importing Flutter into the domain file.
3. Drive `SnakePainter` via `repaint:`; the snapshot `shouldRepaint` pattern
   already in place stays valid.
4. Replace bare `setState(() {})` with targeted listeners for the score header.

⚠️ **Constraint:** `GameState`'s zero-Flutter-import property is the reason 23
unit tests run without a widget tree. If `ChangeNotifier` would compromise that,
prefer a thin `GameController extends ChangeNotifier` that *owns* a plain
`GameState`.

### Supporting work

- [T-07](./tasks.md#t-07--persist-the-score-when-a-run-is-abandoned) — persist an abandoned run (needs the Phase 1 repository)
- Split `start_screen.dart` (755) and `game_over_screen.dart` (688)
- [T-18](./tasks.md#t-18--ci-pipeline) — CI, so the growing suite actually gates merges

**Exit criteria:** a mid-run constraint change preserves the score, `SnakeGame`
has widget tests, CI runs analyze + test on every push.

---

## Phase 3 — Design System

**Goal: one visual language, accessible by default.**

### [T-10](./tasks.md#t-10--design-tokens-spacing-radius-typography) — Tokens

`AppColors` is the only token file. Add `AppSpacing`, `AppRadius`,
`AppTypography`; wire a real `TextTheme` and delete the ~20 now-redundant inline
`fontFamily` strings.

**Converge on one sizing system.** Three run in parallel today
([design-principles.md](../context/design-principles.md#the-three-sizing-systems)).
Recommendation: drop `flutter_screenutil` — two of three screens already do not
use it, and `MediaQuery`-based sizing needs no dependency. ⚠️ Check the outcome
of [T-19](./tasks.md#t-19--review-the-diverged-feature-branch) first; that branch
already removes it.

### [T-11](./tasks.md#t-11--extract-duplicated-widgets) — Components

~350 duplicated lines. `RetroDialog` alone removes ~250. Full ranking in
[components.md](../context/components.md#extraction-candidates).

### [T-12](./tasks.md#t-12--accessibility-pass) — Accessibility

Semantics and touch targets are done. Remaining: remove the `FittedBox`
wrappers that defeat font scaling, floor sizes at 10 sp, fix 3.4:1 contrast,
honour `MediaQuery.disableAnimations`.

**Exit criteria:** no raw spacing or font-size literals in widgets; one sizing
system; contrast passes AA; system font scaling works.

---

## Phase 4 — Depth

**Goal: reasons to come back.**

- [T-16](./tasks.md#t-16--gameplay-depth) — progressive speed (currently a fixed
  200 ms constant, so the game never gets harder), local top-10 leaderboard,
  on-screen d-pad, deeper input queue, pause overlay
- [T-17](./tasks.md#t-17--localization) — `flutter_localizations` + ARB; resolve
  the mixed EN/ID copy
- [T-20](./tasks.md#t-20--upgrade-dependencies) — 39 outdated packages;
  `audioplayers` 5 → 6 is a **major** bump requiring audio-lifecycle re-verification
- [T-08](./tasks.md#t-08--decide-the-tail-follow-rule) — product decision on the
  tail-follow rule

---

## Dependency Graph

```mermaid
graph TD
    T19[T-19 Review diverged branch] --> T10[T-10 Design tokens]
    T19 --> T16[T-16 Gameplay depth]

    T09[T-09 Score repository] --> T04[T-04 Mute control]
    T09 --> T07[T-07 Abandoned-run score]

    T06[T-06 GameState out of build] --> T07
    T06 --> SGTEST[SnakeGame widget tests]
    T06 --> T16

    T10 --> T11[T-11 Extract components]
    T11 --> T12[T-12 Accessibility]

    T18[T-18 CI] -.gates.-> T06
    T18 -.gates.-> T10

    T01[T-01 Security] --> RELEASE([Releasable])
    T02[T-02 Icon] --> RELEASE
    T03[T-03 Privacy policy] --> RELEASE
    T04 --> RELEASE

    style T01 fill:#FF0000,color:#fff
    style T06 fill:#00FF41,color:#000
    style T19 fill:#FFD700,color:#000
    style RELEASE fill:#00BFFF,color:#000
```

Three nodes matter most:

- 🔴 **T-01** blocks a legitimate release outright.
- 🟡 **T-19** is a sequencing gate — resolve it before Phase 3 or 4.
- 🟢 **T-06** unlocks the largest test-coverage gap and three downstream items.

---

## Effort & Impact

| Task | Effort | User impact | Eng. impact | Priority |
|---|---|---|---|---|
| T-01 Security | 1–2 h | — | **Critical** | 🔴 P0 |
| T-03 Privacy policy | 30 m | — | Compliance | 🔴 P0 |
| T-14 Unused deps | 15 m | — | Low | 🔴 P0 |
| T-19 Diverged branch | 1 h | — | **High** (sequencing) | 🔴 P0 |
| T-02 Launcher icon | 1 h | Medium | — | 🔴 P0 |
| T-04 Mute control | 4–6 h | **High** | Medium | 🟠 P1 |
| T-05 Stale high score | 1 h | Medium | Low | 🟠 P1 |
| T-09 Score repository | 3 h | — | **High** | 🟠 P1 |
| T-06 GameState refactor | 1–2 d | Medium | **High** | 🟠 P1 |
| T-07 Abandoned-run score | 2 h | Medium | Low | 🟠 P1 |
| T-18 CI | 3 h | — | High | 🟡 P2 |
| T-10 Design tokens | 1–2 d | Low | **High** | 🟡 P2 |
| T-11 Extract components | 1 d | — | High | 🟡 P2 |
| T-12 Accessibility | 1 d | **High** (a11y users) | Medium | 🟡 P2 |
| T-13 Build config | 2 h | — | Medium | 🟡 P2 |
| T-15 Orientation | 1 h | Low | Low | 🟡 P2 |
| T-16 Gameplay depth | 3–5 d | **High** | Medium | 🟢 P3 |
| T-17 Localization | 1–2 d | Medium | Medium | 🟢 P3 |
| T-20 Dep upgrades | 4 h | — | Medium | 🟢 P3 |
| T-08 Tail-follow rule | 30 m | Low | — | 🟢 P3 |

---

## Explicitly Out of Scope

Recorded so future contributors do not add them speculatively.

| Not planned | Why |
|---|---|
| Clean Architecture / VIPER | ~2,600 lines, one feature, no network. Ceremony would exceed benefit — [adr-001](../decisions/adr-001.md) |
| Bloc / Riverpod / GetX | `setState` plus a `ChangeNotifier` is sufficient. Revisit only if cross-screen shared state appears — [adr-003](../decisions/adr-003.md) |
| DI container (`get_it`, `injectable`) | Two dependencies total. Constructor injection through the repository suffices |
| SQLite / Hive | One integer of state. `SharedPreferences` is correct — [local-storage.md](../context/local-storage.md) |
| Backend / accounts / online leaderboard | Would introduce networking, auth, privacy, and moderation. If pursued, read [networking.md](../context/networking.md#if-networking-is-added-later) first |
| Analytics / crash reporting | Requires a privacy-policy rewrite and a Data Safety declaration. Defer until there are users to learn from |
| Ads / IAP | No monetisation strategy exists |
| Multiplayer | Listed in `README.md` "Fitur Mendatang" but implies a backend and netcode — an order of magnitude beyond current scope |

---

**Related:** [tasks.md](./tasks.md) ·
[implementation-progress.md](./implementation-progress.md) ·
[changelog.md](./changelog.md) · [adr-001](../decisions/adr-001.md)
