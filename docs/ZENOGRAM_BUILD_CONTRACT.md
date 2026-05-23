# Zenogram Build Contract

This document is the source of truth for Zenogram's product scope, architecture, delivery phases, and verification gates.

## Current Execution Reset

As of April 2026, the project is under an Android-first UI reset.

This changes execution order, not final scope:
- final product scope remains multiplatform
- feature slices already implemented in code are not discarded automatically
- no further slice progression is accepted until the Android auth flow and root shell are redesigned to a Telegram-faithful quality bar

Current baseline rule:
- Android is the design reference platform
- the visual and copy baseline is the current official Telegram Android app
- Zenogram custom surfaces may extend Telegram, but they should not look unrelated to Telegram
- the custom `Storage` surface must be built on top of the Telegram Android visual language

## Product Definition

Zenogram is a multiplatform Telegram client built in Flutter with:
- Full Telegram client parity, as far as Telegram APIs, TDLib, `tgcalls`, and account entitlements allow.
- A first-class `Storage` experience built on top of Telegram `Saved Messages`.
- A premium visual system inspired by Telegram, refined with Zenogram themes, glass surfaces, and adaptive motion.
- An Android-first execution baseline that follows Telegram's current Android auth, chat, search, and settings UX structure closely before wider customization resumes.
- No dummy buttons, no shell-only controls, and no dead settings pages.

## Hard Requirements

- Platforms:
  - Android 8.0+
  - iOS/iPadOS
  - Windows 64-bit
  - macOS
  - Linux
- Low-end support:
  - Must remain usable on 4 GB RAM Android devices and similarly constrained desktop/mobile hardware.
  - Premium visuals must degrade gracefully instead of being removed.
- Every shipped control must be connected to:
  - route or action
  - persistent state when applicable
  - business logic or service logic
  - verification coverage

## Core Product Areas

### 1. Telegram Base Client

Zenogram must support the full baseline Telegram client surface where technically and legally supported:
- Authentication
  - phone login
  - QR login where available
  - multi-account
  - logout
- Messaging
  - private chats
  - groups
  - supergroups
  - channels
  - topics/forums
  - saved messages
  - scheduled messages
  - drafts
  - replies
  - forwards
  - edits
  - deletes
  - reactions
  - polls/quizzes
  - inline bots
  - bot keyboards
  - message search
  - pinned messages
  - translations where available
- Media
  - photos
  - videos
  - GIFs
  - voice notes
  - video notes
  - files/documents
  - stickers and emoji packs
  - music/audio
  - in-app media viewer/player
- Calls
  - voice calls
  - video calls
  - group calls
  - live streams / stream participation where supported
- Social and account features
  - stories
  - business surfaces
  - linked devices / active sessions
  - usernames
  - profile editing
  - privacy/security
  - passcode/biometrics
  - folders/archive
  - downloads management
  - notifications

### 2. Zenogram Storage Vault

Storage is built around `Saved Messages` and must feel like a proper file vault:
- Media grid for images and videos
- File list section for documents and other files
- Date-grouped sections
- Direct open/view for media
- Folder upload
- Folder restore/download
- Large-file chunk split and rejoin
- Upload/download queue
- Separate transfer status and history
- Background-safe transfers
- Transfer notifications distinct from chat notifications
- `Balanced` and `Turbo` transfer modes

### 3. Zenogram Preferences

All custom client features must live under `Zenogram Preferences`, not mixed randomly into outer Telegram settings.

Zenogram Preferences will own:
- appearance refinements
- custom chats/messages behavior
- storage vault behavior
- transfer tuning
- performance and battery controls
- extra privacy conveniences
- camera/media refinements
- advanced/debug flags

## Technical Constraints

- Flutter is the product UI layer across all platforms.
- TDLib is the baseline Telegram data/session/sync engine.
- `tgcalls` is the baseline for voice/video/group calling where supported by the target platform.
- Large transfers must be stream-based and chunk-based, not whole-file in-memory operations.
- UI thread must never own heavy media processing, hashing, chunking, or merge work.
- Background work must obey platform rules and degrade safely under thermal/battery pressure.

## Architecture

### Layering

- `presentation`
  - Flutter screens
  - widgets
  - adaptive layout system
  - animation system
  - navigation
- `application`
  - controllers
  - coordinators
  - use cases
  - state machines
- `domain`
  - accounts
  - chats
  - calls
  - storage vault
  - transfers
  - media
  - settings
  - notifications
- `data`
  - TDLib bridge
  - `tgcalls` bridge
  - local database
  - cache/index stores
  - filesystem adapters
  - notification adapters
  - background task adapters

### Required Modules

- `core/platform`
- `core/theme`
- `core/navigation`
- `core/performance`
- `features/accounts`
- `features/auth`
- `features/chats`
- `features/messages`
- `features/search`
- `features/calls`
- `features/stories`
- `features/business`
- `features/settings`
- `features/storage_vault`
- `features/transfers`
- `features/media`
- `features/folders`
- `features/notifications`
- `features/devices`

### Persistence

- App settings registry with typed keys
- Local database for indexes and storage manifests
- File metadata store for vault items and chunk manifests
- Cache policy with bounded size and background cleanup

## UI and Performance Contract

### Visual baseline

- The Android UI reference is the current official Telegram Android app.
- Auth flow, chats, search, settings, tone of copy, list density, and interaction hierarchy must stay close to Telegram unless Zenogram has a deliberate product reason to differ.
- Zenogram should add premium polish through refinement, not through arbitrary redesign.
- Premium polish means:
  - cleaner spacing
  - stronger typography discipline
  - better states and transitions
  - higher-quality wording
  - custom storage surfaces that still feel native to the rest of the app

Zenogram keeps the premium visual direction, but effects must be capability-aware.

### High-capability devices

- richer blur layers
- smoother connected transitions
- deeper shadows and glass elevation
- richer motion

### Low-capability devices

- reduced blur radius
- fewer overlapping translucent layers
- reduced animation duration and complexity
- lower thumbnail prefetch pressure
- lower cache ceilings

### Never allowed

- replacing real features with showcase-only placeholders
- whole-file memory loading for large transfers
- stutter-heavy screens caused by overdraw or unbounded lists
- effect-heavy UI that blocks upload/download reliability

## Delivery Strategy

Zenogram must be built in vertical slices. A slice is not complete until the UI, state, persistence, behavior, and verification are all in place.

### Android UI Reset Gate

Before additional slice work is accepted, Zenogram must complete an Android-only UI reset with these outcomes:
- remove the rejected custom splash flow and rely on the native launch experience
- replace the current branding assets with clean vector branding
- rebuild phone login, code verification, and password entry to Telegram-grade quality
- replace developer-facing boot and error copy with professional product states
- rebuild the Android chats, search, settings, and storage visual layer against a Telegram-faithful baseline
- approve an Android-only UI visualization that covers all app tabs before wider platform-specific visualization resumes

### Phase 0. Planning Freeze

- Freeze scope
- Freeze settings tree
- Freeze architecture boundaries
- Freeze performance rules
- Freeze verification rules

### Phase 1. Core Foundation

- app shell
- theme system
- navigation system
- platform abstraction layer
- settings registry
- local persistence foundation
- notification abstraction
- performance capability profiles

### Phase 2. Auth and Accounts

- Telegram login flow
- account session persistence
- multi-account switching
- logout/account removal
- linked devices surface foundation

### Phase 3. Real-Time Chat Core

- chat list
- folder/archive integration
- chat screen
- sending/editing/deleting/replying/forwarding
- message search
- media attachment flow
- proper live updates on resume and in foreground

### Phase 4. Telegram Surface Parity

- calls
- video calls
- group calls/live streams
- stories
- business surfaces
- bots/inline buttons
- topics
- downloads manager
- privacy/security/devices/folders settings

### Phase 5. Storage Vault Core

- saved messages vault index
- media grid
- file list
- date sections
- folder upload
- large-file chunk split and manifest writing
- chunk rejoin and restore/download
- vault-specific search/filter/sort

### Phase 6. Transfers and Background Work

- transfer queue engine
- `Balanced` and `Turbo`
- progress notifications
- separate storage notification channel/category
- retry/error handling
- battery/thermal-aware fallback
- background continuation rules per platform

### Phase 7. Zenogram Preferences

- implement Zenogram custom sections
- import Cherrygram-inspired features selectively
- bind each preference to real behavior
- no custom setting ships without actual effect

### Phase 8. Adaptive Polish

- premium motion refinement
- adaptive blur and glass tuning
- tablet and desktop layout refinement
- accessibility, localization, and keyboard shortcuts

### Phase 9. Hardening

- regression pass
- low-end device pass
- battery/thermal pass
- resume/sync reliability pass
- release readiness pass

## Verification Gates

Every phase must pass:
- `flutter analyze`
- automated tests relevant to the slice
- manual flow verification
- persistence verification after restart
- route audit for dead controls
- state audit for no-op settings

### Mandatory Product Gates

- No visible button without a real action
- No settings tile without a real persisted behavior or a clearly disabled-by-capability state
- Chat updates must arrive in real time and resume cleanly after backgrounding
- Upload/download progress must be available both in-app and through notifications where supported
- Storage transfer notifications must be separable from standard chat notifications
- Large transfers must not crash low-memory devices
- Android 8 compatibility must be preserved throughout development

## Risk Register

### Technical risks

- TDLib and `tgcalls` integration complexity in Flutter
- platform-specific background execution limits
- large-file chunking correctness and recovery
- thermal throttling and battery restrictions on Android
- media indexing cost on low-memory devices

### Product risks

- overloading settings structure
- letting custom features leak into standard Telegram settings
- building UI ahead of service boundaries
- shipping desktop/mobile inconsistency

### Scope rule

Telegram server-side restrictions, account entitlements, and API limitations still apply. Zenogram will provide parity where technically supported; it will not rely on promises that require bypassing Telegram server rules.
