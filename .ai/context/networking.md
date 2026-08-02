# Networking

## Table of Contents

- [Status](#status)
- [Verification](#verification)
- [Why There Is No Network Layer](#why-there-is-no-network-layer)
- [Platform Network Configuration](#platform-network-configuration)
- [If Networking Is Added Later](#if-networking-is-added-later)

---

## Status

> **This application has no networking layer.**
>
> There are no APIs, no HTTP clients, no interceptors, no authentication, no
> refresh tokens, no retry policy, no timeouts, no serialization models, and no
> network error handling — because no network call is ever made.

Every item the standard networking checklist asks for is therefore
**Unable to determine from current implementation — the layer does not exist.**

| Checklist item | Status |
|---|---|
| Base URL | ❌ None. No URL string exists in `lib/` |
| API client (`http`, `dio`, `chopper`, `retrofit`) | ❌ Not a dependency |
| Interceptors | ❌ N/A |
| Authentication headers | ❌ N/A — no auth exists |
| Refresh tokens | ❌ N/A |
| Retry strategy | ❌ N/A |
| Timeout handling | ❌ N/A |
| Response caching | ❌ N/A |
| Serialization (`json_serializable`, `freezed`) | ❌ Not a dependency. No `fromJson`/`toJson` in `lib/` |
| Network error handling | ❌ N/A |
| Connectivity detection | ❌ `connectivity_plus` not a dependency |
| WebSockets / gRPC | ❌ None |

## Verification

Two independent checks were run against the current tree.

**1. Dependency manifest** — `pubspec.yaml` declares five runtime dependencies:
`flutter`, `cupertino_icons`, `audioplayers`, `shared_preferences`,
`flutter_screenutil`, `package_info_plus`. None is a networking package.

**2. Source scan** — a grep across `lib/` for
`http://`, `https://`, `HttpClient`, `Dio(`, `Uri.parse`, `firebase`,
`analytics`, and `crashlytics` returned **zero matches**.

> ⚠️ A naive `grep -c http pubspec.yaml` returns `5`, and `grep -c dio` returns
> `2`. These are **substring false positives** from documentation URLs
> (`https://flutter.dev/...`) and from the word `au`**`dio`**`players`. Likewise
> `grep -c hive` matches `arc`**`hive`**`d`. Do not treat those counts as
> evidence of a network or database layer.

## Why There Is No Network Layer

The product is a fully offline single-player arcade game. Its complete
persisted state is one integer in `SharedPreferences` — see
[local-storage.md](./local-storage.md). There is no account, no leaderboard
backend, no telemetry, and no remote configuration.

Consequences worth knowing:

- **Offline support is not a feature; it is the entire operating mode.** There
  is no "offline mode", no sync queue, no conflict resolution, and no
  reachability check, because there is nothing to be offline *from*.
- **`PRIVACY_POLICY.md` §4 overstates the implementation.** It says the app
  *"dapat menampilkan iklan atau menggunakan layanan analitik pihak ketiga"*
  (may display ads or use third-party analytics). No ads SDK and no analytics
  SDK exist in the code. The policy describes a possible future, not the
  shipped app. Flagged in [tasks.md](../planning/tasks.md).

## Platform Network Configuration

Although no code makes network calls, the platform manifests still carry
Flutter's tooling defaults:

| File | Declares | Applies to |
|---|---|---|
| `android/app/src/debug/AndroidManifest.xml` | `android.permission.INTERNET` | **Debug builds only** |
| `android/app/src/profile/AndroidManifest.xml` | `android.permission.INTERNET` | **Profile builds only** |
| `android/app/src/main/AndroidManifest.xml` | *(no permissions at all)* | **Release builds** |

This is Flutter's standard scaffold: the debug/profile permission exists solely
so the Flutter tool can attach for hot reload and DevTools. **The shipped
release APK requests zero permissions**, which is accurate for this app and
worth preserving.

`ios/Runner/Info.plist` contains no `NSAppTransportSecurity` block and no
network-related usage descriptions — correct, since nothing networks.

## If Networking Is Added Later

The most likely trigger is the online leaderboard listed under *"Fitur
Mendatang"* in `README.md` and as roadmap item 20. Guidance for that work, so
the first implementation does not repeat the mistakes already catalogued
elsewhere in this knowledge base:

1. **Introduce a repository layer first.** `SharedPreferences` is currently
   reached directly from three widgets
   ([local-storage.md](./local-storage.md#known-issues) issue 2). Do not
   replicate that shape with an HTTP client — put both behind a
   `ScoreRepository` so the local and remote sources share one interface.
2. **Add DI at the same time.** There is none today
   ([app-architecture.md](./app-architecture.md#dependency-injection)). A
   network client constructed inline inside a `State` is untestable.
3. **Release builds will need the `INTERNET` permission moved** into
   `main/AndroidManifest.xml`. This is a store-listing–visible change.
4. **The privacy policy must be revised before, not after**, any analytics or
   ads SDK ships — and a data-safety declaration will be required by Google
   Play.
5. **Keep `GameState` offline-pure.** It is the only clean boundary in the
   codebase ([app-architecture.md](./app-architecture.md#why-not-the-named-patterns));
   network concerns must not leak into it.

---

**Related:** [local-storage.md](./local-storage.md) ·
[platform-services.md](./platform-services.md) ·
[project-context.md](./project-context.md#what-this-app-does-not-have) ·
[roadmap.md](../planning/roadmap.md)
