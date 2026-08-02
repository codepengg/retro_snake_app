# Release Process

## Table of Contents

- [⚠️ Blocking Security Issue](#️-blocking-security-issue)
- [Versioning](#versioning)
- [Identifiers](#identifiers)
- [Environments & Flavors](#environments--flavors)
- [Android Build](#android-build)
- [Android Signing](#android-signing)
- [iOS Build](#ios-build)
- [Other Platforms](#other-platforms)
- [Build Commands](#build-commands)
- [Pre-Release Checklist](#pre-release-checklist)
- [CI/CD](#cicd)
- [Store Readiness Gaps](#store-readiness-gaps)

---

## ⚠️ Blocking Security Issue

> **A keystore password is committed to git and the repository has a GitHub
> remote.** Full analysis and remediation steps are in
> [`SECURITY_REMEDIATION.md`](../../SECURITY_REMEDIATION.md) at the repo root.

| Fact | Detail |
|---|---|
| File | `.env` at repository root |
| Contents | `keystorePassword=…`, `keystoreAlias=…` |
| Tracked in git | ✅ Yes — introduced in commit `04f721f` |
| In `.gitignore` | ❌ No |
| Remote | `https://github.com/codepengg/retro_snake_app.git` |
| Read by the build? | ❌ **No.** Gradle reads `android/key.properties`, which is untracked |

`.env` is a redundant leftover — removing it costs nothing functionally. The
password alone cannot sign an APK without the `.jks`, but it removes the last
line of defence if the keystore is ever leaked.

**Status: not yet remediated.** Rotation, not history rewriting, is what
actually closes the exposure — forks and GitHub's object cache survive a
force-push.

---

## Versioning

Single source of truth: `pubspec.yaml`.

```yaml
version: 1.2.0+6  # MINOR: Refactored UI with Retro theme and fixed gameplay bugs
```

| Component | Value | Propagates to |
|---|---|---|
| Build name | `1.2.0` | Android `versionName`, iOS `CFBundleShortVersionString` |
| Build number | `6` | Android `versionCode`, iOS `CFBundleVersion` |

Android reads these via the Flutter Gradle plugin:

```kotlin
versionCode = flutter.versionCode
versionName = flutter.versionName
```

iOS reads `$(FLUTTER_BUILD_NAME)` / `$(FLUTTER_BUILD_NUMBER)` from `Info.plist`.

⚠️ `ios/Runner.xcodeproj/project.pbxproj` also contains a stale hardcoded
`MARKETING_VERSION = 1.0` and `CURRENT_PROJECT_VERSION = 1`. These are
overridden by the Flutter variables at build time but are misleading when read
in Xcode.

Overridable per build: `flutter build apk --build-name=1.2.1 --build-number=7`.

The version history is tracked in [changelog.md](../planning/changelog.md).

---

## Identifiers

| Platform | Identifier | Source |
|---|---|---|
| Dart package | `retro_snake` | `pubspec.yaml` `name:` |
| Repository / folder | `retro_snake_app` | — |
| Android `applicationId` | `dev.pengg.retro_snake_app` | `android/app/build.gradle.kts` |
| Android `namespace` | `dev.pengg.retro_snake_app` | same |
| iOS bundle id | `dev.pengg.retroSnakeApp` | `project.pbxproj` |
| iOS test bundle id | `com.example.retroSnakeApp.RunnerTests` | `project.pbxproj` |
| Android app label | `Retro Snake` | `AndroidManifest.xml` |
| iOS `CFBundleName` | `Retro Snake` | `Info.plist` |
| iOS `CFBundleDisplayName` | `Retro Snake App` | `Info.plist` |

⚠️ **Four separate inconsistencies here:**

1. Android uses `retro_snake_app` (snake_case), iOS uses `retroSnakeApp`
   (camelCase). These are permanently distinct identifiers once published.
2. The iOS **test** bundle id still carries the `com.example.` placeholder.
3. iOS display name (`Retro Snake App`) differs from the Android label
   (`Retro Snake`).
4. `android/app/build.gradle.kts` still contains the scaffold `TODO: Specify
   your own unique Application ID` comment even though the id *has* been set.

Items 1 and 3 are cosmetic but user-visible; item 2 should be fixed before any
TestFlight submission.

---

## Environments & Flavors

**None.** There is no environment strategy of any kind.

| Mechanism | Status |
|---|---|
| Android product flavors | ❌ 0 declared |
| iOS schemes | ❌ Only `Runner.xcscheme` |
| `--dart-define` | ❌ Not used anywhere |
| Environment config classes | ❌ None |
| `.env` consumption | ❌ Present but **never read** by Gradle or Dart |
| Firebase environments | ❌ No Firebase |

The only build-type distinction is Android `debug` / `profile` / `release`,
which differ solely by the `INTERNET` permission Flutter's tooling requires —
see [platform-services.md](./platform-services.md#permissions).

This is appropriate for a single offline game with no backend. It becomes a gap
the moment a leaderboard API is added.

---

## Android Build

`android/app/build.gradle.kts`:

| Setting | Value |
|---|---|
| Android Gradle Plugin | 8.9.1 |
| Kotlin | 2.1.0 |
| Java / JVM target | 11 |
| `compileSdk` | `flutter.compileSdkVersion` *(inherited)* |
| `minSdk` | `flutter.minSdkVersion` *(inherited)* |
| `targetSdk` | `flutter.targetSdkVersion` *(inherited)* |
| `ndkVersion` | `flutter.ndkVersion` *(inherited)* |

⚠️ **No SDK level is explicitly pinned.** All four are inherited from whichever
Flutter SDK builds the project, so upgrading Flutter silently changes
`targetSdk` — which Google Play treats as a compliance-relevant value. Pinning
these is recommended before the next store submission.

**Minification is off.** The `release` block has `isMinifyEnabled` commented
out, so no R8 shrinking or obfuscation runs and no `proguard-rules.pro` exists.
Given there is no reflection-based serialization in the app, enabling R8 is
low-risk and would reduce APK size.

`android/gradle.properties` allocates generous heap:
`org.gradle.jvmargs=-Xmx8G -XX:MaxMetaspaceSize=4G`.

---

## Android Signing

Correctly implemented via an untracked properties file:

```kotlin
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

signingConfigs {
    create("release") {
        val storeFileProp = keystoreProperties.getProperty("storeFile")
        if (storeFileProp != null) { storeFile = file(storeFileProp) }
        keyAlias     = keystoreProperties.getProperty("keyAlias")
        keyPassword  = keystoreProperties.getProperty("keyPassword")
        storePassword = keystoreProperties.getProperty("storePassword")
    }
}
```

`android/key.properties.example` is committed as the template and explicitly
warns: *"Do NOT commit your real keystore or `key.properties` with secrets."*

| File | Tracked | Correct? |
|---|---|---|
| `android/key.properties.example` | ✅ | ✅ Template only |
| `android/key.properties` | ❌ | ✅ Correctly ignored |
| `*.jks` / `*.keystore` | ❌ | ✅ Not in repo |
| `.env` | ✅ | ❌ **Leaks the same password** — see above |

⚠️ Neither `.env`, `*.jks`, `*.keystore`, nor `android/key.properties` appears
in `.gitignore`. Only the absence of those files has prevented further leaks.

⚠️ If `key.properties` is missing, the release build **fails** rather than
falling back to debug signing. That is the safe behaviour and is intentional per
the inline comment.

---

## iOS Build

| Setting | Value |
|---|---|
| Code signing | `CODE_SIGN_STYLE = Automatic` |
| Identity | `iPhone Developer` |
| Development team | ❌ **Not set** |
| Bundle id | `dev.pengg.retroSnakeApp` |
| Deployment target | *Unable to determine — not explicitly set in the inspected config* |
| Orientations | Portrait + landscape (overridden by the Dart-side portrait lock) |
| ProMotion | `CADisableMinimumFrameDurationOnPhone = true` |
| Launch screen | `LaunchScreen.storyboard` |

⚠️ With no `DEVELOPMENT_TEAM`, archiving for distribution requires manual team
selection in Xcode. There are no provisioning profiles or certificates in the
repo (correct), and no `ExportOptions.plist`.

`ios/Runner/Assets.xcassets/LaunchImage.imageset/` still contains the default
Flutter placeholder.

---

## Other Platforms

`web/`, `macos/`, `linux/`, and `windows/` directories exist but contain
**unmodified Flutter scaffolds**. No icons, metadata, signing, or store
configuration has been customised for any of them.

`web/manifest.json` and `web/index.html` are defaults. The app *runs* on these
platforms — the portrait lock is a no-op on desktop, so
`StartScreen._buildLandscapeLayout()` is reachable there — but none is
release-configured.

---

## Build Commands

```bash
# Verify first — all three must pass
flutter analyze          # currently: No issues found
flutter test             # currently: All tests passed (30 tests)

# Android
flutter build apk --release              # single universal APK
flutter build apk --split-per-abi        # smaller per-architecture APKs
flutter build appbundle --release        # AAB — required for Play Store

# iOS
flutter build ios --release
flutter build ipa --release

# Desktop / web
flutter build macos && flutter build windows && flutter build linux
flutter build web --release
```

`flutter build apk --debug` was verified working during the last change set.

---

## Pre-Release Checklist

Derived from the current state of the project. Unchecked items are real gaps.

**Blocking**

- [ ] Rotate the keystore password and remove `.env` — [`SECURITY_REMEDIATION.md`](../../SECURITY_REMEDIATION.md)
- [ ] Add `.env`, `*.jks`, `*.keystore`, `android/key.properties` to `.gitignore`
- [ ] Replace the default `@mipmap/ic_launcher` with real app icons
- [ ] Reconcile `PRIVACY_POLICY.md` §4 with reality (no ads, no analytics) — [platform-services.md](./platform-services.md#not-implemented)

**Should fix**

- [ ] Pin `compileSdk` / `minSdk` / `targetSdk` explicitly
- [ ] Fix the iOS test bundle id (`com.example.…`)
- [ ] Set `DEVELOPMENT_TEAM` for iOS distribution
- [ ] Align Android/iOS app names and bundle-id casing
- [ ] Add a mute control before shipping auto-playing audio — [roadmap.md](../planning/roadmap.md) item 14
- [ ] Resolve the portrait-lock vs. `Info.plist` landscape contradiction
- [ ] Remove unused deps `package_info_plus`, `cupertino_icons`

**Verify**

- [ ] `flutter analyze` clean
- [ ] `flutter test` green
- [ ] Bump `version:` in `pubspec.yaml`
- [ ] Update [changelog.md](../planning/changelog.md)

---

## CI/CD

**None.** There is no `.github/` directory, no `codemagic.yaml`, no
`bitrise.yml`, no `fastlane/`, and no Git hooks.

Every build, test run, and store upload is manual.

Recommended minimum (roadmap item 21):

```yaml
# .github/workflows/ci.yml — proposed, not yet present
name: CI
on: [push, pull_request]
jobs:
  verify:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: subosito/flutter-action@v2
        with: { flutter-version: '3.35.1' }
      - run: flutter pub get
      - run: flutter analyze --fatal-infos
      - run: flutter test
```

A secret-scanning step (`gitleaks`) should be added alongside it, given the
`.env` incident.

---

## Store Readiness Gaps

| Gap | Store impact |
|---|---|
| Default Flutter launcher icon | **Rejection risk** on both stores |
| No mute for auto-playing audio | Common one-star review driver |
| Privacy policy overstates data collection | Play Data Safety declaration mismatch |
| No screenshots / store listing assets in repo | Manual step, untracked |
| `targetSdk` not pinned | Play enforces a minimum `targetSdk`; inheriting it is fragile |
| No R8/minification | Larger APK than necessary |
| Mixed-language UI copy | Confusing for reviewers and users — [ui-system.md](./ui-system.md#copy--localization) |
| No crash reporting | No post-release visibility into failures |

---

**Related:** [project-context.md](./project-context.md) ·
[platform-services.md](./platform-services.md) ·
[changelog.md](../planning/changelog.md) · [roadmap.md](../planning/roadmap.md) ·
[`SECURITY_REMEDIATION.md`](../../SECURITY_REMEDIATION.md)
