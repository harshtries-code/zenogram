<p align="center">
  <img src="assets/branding/zenogram_logo_exact.png" alt="Zenogram" width="180">
</p>

<h1 align="center">Zenogram</h1>

<p align="center">
  A Telegram client built around the way we actually keep things: real chats on one side,
  a private storage vault on the other.
</p>

<p align="center">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.11-0175C2?logo=dart&logoColor=white">
  <img alt="Platforms" src="https://img.shields.io/badge/Platforms-Android%20%C2%B7%20iOS%20%C2%B7%20Desktop-lightgrey">
  <img alt="License" src="https://img.shields.io/badge/License-MIT-green">
</p>

Zenogram is a multiplatform Telegram client built in Flutter on top of TDLib. It pairs the
usual Telegram experience with two things we care about specifically:

- **Storage Vault** - a Google-Photos-like home for files backed by Telegram Saved Messages,
  including folder trees, chunked uploads for large files, persistent transfer queues and restore.
- **Zenogram Preferences** - the appearance, chat, message, transfer and performance controls
  we actually use, each wired to real behavior instead of decorative settings.

The product target is multiplatform; the current execution order is Android-first, with the
auth and chat surfaces being brought to a faithful baseline before the remaining slices.

<p align="center">
  <img src="docs/zenogram_ui_visualization.png" alt="Zenogram UI direction" width="720">
</p>

## What is in the repo

| Area | What lives here |
| --- | --- |
| `lib/core/` | Bootstrap, settings, theme, notifications, device capability and the TDLib runtime layer |
| `lib/features/` | Accounts, auth, chats, messages, search, calls, stories, business, privacy, security, storage vault and the other product slices |
| `lib/ui/` | App shell, auth flow, screens and shared visual components |
| `android/`, `ios/`, `linux/`, `macos/`, `windows/` | Platform runners and build configuration |
| `docs/` | Feature matrix, build contract, backlogs and UI direction |
| `test/` | Unit and widget tests across the core and feature layers (62 test files today) |

The full product definition is in
[ZENOGRAM_FEATURE_MATRIX.md](./docs/ZENOGRAM_FEATURE_MATRIX.md) and
[ZENOGRAM_BUILD_CONTRACT.md](./docs/ZENOGRAM_BUILD_CONTRACT.md).

## Get a working build

The app fails closed without Telegram API credentials. There are no keys in source: both values
come from `--dart-define` flags at build time.

> Get your own `api_id` and `api_hash` at [my.telegram.org/apps](https://my.telegram.org/apps).
> If a key was ever committed or shared, delete that Telegram app entry and create a new one -
> rotating the key is the only reliable fix, since old values stay in git history and old APKs.

### Prerequisites

- Flutter SDK with Dart ^3.11.1
- Android SDK + JDK 21 for Android builds
- Your Telegram `api_id` / `api_hash`

### Android debug build

```powershell
flutter build apk --debug `
  --dart-define=TELEGRAM_API_ID=<your-id> `
  --dart-define=TELEGRAM_API_HASH=<your-hash>
```

### Android release build

Release builds sign with `android/zenogram-release.keystore`. Put its details in the
gitignored `android/key.properties`:

```properties
storePassword=<keystore-password>
keyPassword=<key-password>
keyAlias=zenogram
storeFile=../zenogram-release.keystore
```

Back up the keystore and its passwords outside this repository - losing the keystore means the
app identity can never be updated on installed devices. A release build without
`key.properties` fails with a clear error instead of silently signing with debug keys.

```powershell
flutter build apk --release `
  --dart-define=TELEGRAM_API_ID=<your-id> `
  --dart-define=TELEGRAM_API_HASH=<your-hash>
```

### Run the tests

```powershell
flutter test
```

## Local setup for this workspace

These are the paths on the machine where Zenogram is currently being developed. On another
machine, point them at your own SDKs (or let `android/local.properties` do it) rather than
hardcoding paths in source.

| Tool | Path |
| --- | --- |
| Project root | `D:\Documents D\open source apps\zenogram` |
| Flutter SDK | `D:\flutter` |
| Android SDK | `D:\Android\Sdk` |
| JDK / Gradle | `D:\jdk-21` (`JAVA_HOME`), `D:\.gradle` (`GRADLE_USER_HOME`) |

## Downloads

Prebuilt Android APKs are published on the
[Releases page](https://github.com/harshtries-code/zenogram/releases). Release notes there
describe what changed in each build. Debug APKs are intentionally not published because they
can embed development credentials.

## Planning docs

- [ZENOGRAM_BUILD_CONTRACT.md](./docs/ZENOGRAM_BUILD_CONTRACT.md) - product definition, architecture, phase gates
- [ZENOGRAM_FEATURE_MATRIX.md](./docs/ZENOGRAM_FEATURE_MATRIX.md) - Telegram parity, vault and preferences scope
- [IMPLEMENTATION_BACKLOG.md](./docs/IMPLEMENTATION_BACKLOG.md) - implemented slices and what remains
- [UI_RESET_BACKLOG.md](./docs/UI_RESET_BACKLOG.md) - Android UI reset gate
- [zenogram_ui_visualization.html](./docs/zenogram_ui_visualization.html) - interactive UI direction

## Project status

Zenogram is actively being built. Implemented feature slices and an in-progress Android UI
reset coexist in this repository, and the planning documents above are the source of truth for
what ships next. No UI surface should ship as a dummy shell, and no later slice should proceed
on top of a rejected Android UX.

## License

[MIT](./LICENSE) (c) 2026 harshtries-code
