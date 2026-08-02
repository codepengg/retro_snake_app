# Platform Services

## Table of Contents

- [Summary Matrix](#summary-matrix)
- [App Lifecycle](#app-lifecycle)
- [Audio](#audio)
- [Keyboard & Text Input](#keyboard--text-input)
- [Orientation & Display](#orientation--display)
- [Permissions](#permissions)
- [Not Implemented](#not-implemented)
- [Plugin Inventory](#plugin-inventory)

---

## Summary Matrix

| Service | Status | Implementation |
|---|---|---|
| App lifecycle | ✅ | `WidgetsBindingObserver` on `StartScreen` and `SnakeGame` |
| Audio playback | ✅ | `audioplayers ^5.0.0`, four MP3 assets |
| Keyboard input | ✅ | `KeyboardListener` + `FocusNode` |
| Orientation lock | ✅ | `SystemChrome.setPreferredOrientations` |
| Local persistence | ✅ | `shared_preferences` — see [local-storage.md](./local-storage.md) |
| Push notifications | ❌ | Not implemented |
| Local notifications | ❌ | Not implemented |
| Deep links / App Links | ❌ | Not implemented |
| Background execution | ❌ | Not implemented |
| Runtime permissions | ❌ | None requested |
| Camera / Gallery | ❌ | Not implemented |
| Location / GPS | ❌ | Not implemented |
| Bluetooth / NFC | ❌ | Not implemented |
| Biometrics | ❌ | Not implemented |
| File picker / Contacts | ❌ | Not implemented |
| Haptics / Vibration | ❌ | Not implemented |
| Share sheet | ❌ | Not implemented |
| In-app purchases | ❌ | Not implemented |
| Analytics | ❌ | Not implemented |
| Crash reporting | ❌ | Not implemented |
| Networking | ❌ | See [networking.md](./networking.md) |

**The release build requests zero Android permissions.** This is accurate for
what the app does and is worth preserving.

---

## App Lifecycle

Two screens observe lifecycle transitions. `GameOverScreen` does **not** — it
has no audio and its timers self-cancel on `!mounted`.

### `SnakeGame`

```dart
@override
void didChangeAppLifecycleState(AppLifecycleState state) {
  final gameState = _gameState;

  switch (state) {
    case AppLifecycleState.resumed:
      // Deliberately does NOT auto-resume the game: the player is not
      // necessarily looking at the screen yet, and resuming a snake mid-move
      // without consent loses runs. They press RESUME when ready.
      if (gameState?.status == GameStatus.playing) {
        _playBackgroundMusic();
      }
    case AppLifecycleState.paused:
    case AppLifecycleState.inactive:
    case AppLifecycleState.detached:
    case AppLifecycleState.hidden:
      _bgAudioPlayer.stop();
      if (gameState != null && gameState.status == GameStatus.playing) {
        gameState.togglePause();
        if (mounted) setState(() {});
      }
  }
}
```

| Transition | Effect |
|---|---|
| → background | Stop music; pause the game if it was playing |
| → foreground | Resume music **only if** status is still `playing`. Game is **not** auto-unpaused |

The exhaustive `switch` over `AppLifecycleState` (including `hidden`, added in
Flutter 3.13) means a new enum member becomes a compile error rather than
silent fall-through.

### `StartScreen`

```dart
// Only stop here. Disposing on background left the player unusable on
// resume (and double-disposed it in dispose()); dispose() is the sole
// owner of the player's lifetime.
switch (state) {
  case AppLifecycleState.paused:
  case AppLifecycleState.inactive:
  case AppLifecycleState.detached:
  case AppLifecycleState.hidden:
    _audioPlayer.stop();
  case AppLifecycleState.resumed:
    _playStartScreenSound();
}
```

### The lifecycle rule

> **`dispose()` is the sole owner of `AudioPlayer` lifetime. Lifecycle
> callbacks may call `stop()`, never `dispose()`.**

Violating this previously produced a disposed-player-reuse crash and a double
dispose. It is recorded as a comment at the call site.

```mermaid
stateDiagram-v2
    [*] --> Foreground
    Foreground --> Background: paused/inactive/detached/hidden
    Background --> Foreground: resumed
    Foreground --> [*]: dispose()

    note right of Background
        stop() audio
        pause game if playing
        NEVER dispose()
    end note

    note right of Foreground
        resume audio if still playing
        game stays paused
    end note
```

---

## Audio

`audioplayers ^5.0.0` (5.2.1 resolved; **6.8.1 available** — a major version
behind).

### Assets

All four are re-encoded to **96 kbps mono, 44.1 kHz**, metadata stripped:

| File | Size | Role | Release mode |
|---|---|---|---|
| `playing-sound-effect.mp3` | 3.1 MB | Gameplay music | `ReleaseMode.loop` |
| `start-screen-sound-effect.mp3` | 2.1 MB | Menu music | `ReleaseMode.stop` |
| `crash-wall-sound-effect.mp3` | 20 KB | Death SFX | one-shot |
| `eating-sound-effect.mp3` | 12 KB | Food SFX | one-shot |

Total **5.0 MB**, down from 14 MB at 256 kbps stereo. Declared in `pubspec.yaml`
via the directory entry `assets/sounds/`.

### Player allocation

| Screen | Players |
|---|---|
| `StartScreen` | 1 — `_audioPlayer` (menu music) |
| `SnakeGame` | 2 — `_audioPlayer` (SFX), `_bgAudioPlayer` (looping music) |
| `GameOverScreen` | 0 |

Separating SFX from music means an eat sound never interrupts the loop.

### Rules

**Restart guard** — never restarts an already-playing loop:

```dart
Future<void> _playBackgroundMusic() async {
  try {
    if (_bgAudioPlayer.state == PlayerState.playing) return;
    await _bgAudioPlayer.setReleaseMode(ReleaseMode.loop);
    if (_bgAudioPlayer.state == PlayerState.paused) {
      await _bgAudioPlayer.resume();
    } else {
      await _bgAudioPlayer.play(AssetSource('sounds/playing-sound-effect.mp3'));
    }
  } catch (e) {
    debugPrint('Background music error: $e');
  }
}
```

**Failure is non-fatal** — every playback call is wrapped in `try/catch` and
only `debugPrint`s. Missing or corrupt audio never breaks gameplay.

**Disposal** uses `unawaited` because `dispose()` is synchronous but
`AudioPlayer.dispose()` returns a `Future`:

```dart
unawaited(_audioPlayer.dispose());
unawaited(_bgAudioPlayer.dispose());
```

### ⚠️ No mute control

Music auto-plays on launch with **no way to disable it**. There is no settings
screen, no volume control, and no persisted preference. This is the single
highest-impact product gap — see [roadmap.md](../planning/roadmap.md) item 14.

No audio-session category, ducking, or interruption handling (incoming call,
other app playing music) is configured on either platform.

---

## Keyboard & Text Input

`SnakeGame` wraps its subtree in a `KeyboardListener`:

```dart
KeyboardListener(
  focusNode: _focusNode,
  onKeyEvent: _handleKeyboardEvent,
  autofocus: true,
  child: Scaffold(…),
)
```

Focus is also requested explicitly after the first frame:

```dart
WidgetsBinding.instance.addPostFrameCallback((_) {
  if (mounted) _focusNode.requestFocus();
});
```

Bindings: arrow keys → direction, Space → pause. Only `KeyDownEvent` is
handled; everything else is ignored. Full rules in
[business-rules.md](./business-rules.md#direction-input).

There are no text fields anywhere in the app, so there is no soft-keyboard
handling — though `android:windowSoftInputMode="adjustResize"` is declared in
the manifest (Flutter scaffold default).

---

## Orientation & Display

`main.dart`:

```dart
SystemChrome.setPreferredOrientations([
  DeviceOrientation.portraitUp,
  DeviceOrientation.portraitDown,
]);
```

⚠️ **This conflicts with the iOS manifest.** `ios/Runner/Info.plist` declares
landscape support:

```xml
<key>UISupportedInterfaceOrientations</key>
<array>
  <string>UIInterfaceOrientationPortrait</string>
  <string>UIInterfaceOrientationLandscapeLeft</string>
  <string>UIInterfaceOrientationLandscapeRight</string>
</array>
```

The Dart-side lock wins at runtime, so landscape never renders on mobile — which
makes `StartScreen._buildLandscapeLayout()` dead code on phones and tablets. It
still renders on desktop and web. Either remove the landscape layout or relax
the lock; the current state is contradictory.

`Info.plist` also sets `CADisableMinimumFrameDurationOnPhone = true`, enabling
120 Hz ProMotion rendering.

No status-bar styling, immersive/fullscreen mode, or wakelock is configured. The
screen can dim mid-game.

---

## Permissions

**Zero permissions are requested at runtime.** No `permission_handler`
dependency exists.

Declared permissions by build type:

| Manifest | Permissions | Applies to |
|---|---|---|
| `main/AndroidManifest.xml` | *(none)* | **Release** |
| `debug/AndroidManifest.xml` | `INTERNET` | Debug only |
| `profile/AndroidManifest.xml` | `INTERNET` | Profile only |

The debug/profile `INTERNET` permission is Flutter's standard scaffold — the
tool needs it to attach for hot reload and DevTools. It is **not** merged into
release builds.

`ios/Runner/Info.plist` contains no `NS*UsageDescription` keys, correctly, since
no protected resource is accessed.

The manifest also carries Flutter's default `<queries>` block for
`ACTION_PROCESS_TEXT`, used by the engine's text-processing plugin.

---

## Not Implemented

Each verified by grepping `pubspec.yaml` and the platform manifests.

| Service | Evidence of absence |
|---|---|
| Push notifications | No `firebase_messaging`, no `flutter_local_notifications`. No `google-services.json` / `GoogleService-Info.plist` |
| Deep links | `AndroidManifest.xml` declares only `MAIN` + `LAUNCHER` intent filters. No `<data>` elements, no `android:autoVerify`. No `CFBundleURLTypes` in `Info.plist` |
| Background execution | No `workmanager`, no `android:foregroundServiceType`, no `UIBackgroundModes`. All timers are foreground-only and paused on background |
| Biometrics | No `local_auth` |
| Camera / Gallery | No `camera`, `image_picker` |
| Location | No `geolocator`, `location` |
| Bluetooth / NFC | No plugins, no manifest features |
| Haptics | `HapticFeedback` never called — a notable miss for a game |
| Share | No `share_plus` |
| In-app review | No `in_app_review` |
| Analytics / Crash reporting | No Firebase, Sentry, or Crashlytics. Error handling is `debugPrint` only |
| App icons (custom) | `@mipmap/ic_launcher` — **Flutter default icon**, not customised |

⚠️ **`PRIVACY_POLICY.md` §4 claims the app may show ads or use third-party
analytics.** Neither exists in the code. The policy describes intent, not
implementation. Tracked in [tasks.md](../planning/tasks.md).

---

## Plugin Inventory

| Plugin | Version | Platform channels used | Status |
|---|---|---|---|
| `audioplayers` | `^5.0.0` | Android, iOS, macOS, Linux, Windows, Web | ✅ Active. **6.8.1 available** |
| `shared_preferences` | `^2.2.2` | All | ✅ Active. 2.5.5 available |
| `flutter_screenutil` | `^5.9.0` | Pure Dart, no channels | ✅ Active |
| `package_info_plus` | `^5.0.0` | All | ❌ **Never imported** — 10.2.1 available |
| `cupertino_icons` | `^1.0.8` | Font asset only | ❌ **Never imported** |

Removing the two unused dependencies drops native plugin registration on six
platforms for no functional loss — see [tasks.md](../planning/tasks.md).

---

**Related:** [networking.md](./networking.md) ·
[local-storage.md](./local-storage.md) · [release-process.md](./release-process.md) ·
[business-rules.md](./business-rules.md#audio-rules)
