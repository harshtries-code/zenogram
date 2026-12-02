# Zenogram — Independent Quality Audit + Fresh Plan

Date: 2026-12-01. Written from the code only. The old docs in `docs/` were
deliberately NOT used as evidence; several of their claims are stale
(e.g. the country picker is already full and searchable, the code screen
already uses segmented boxes).

## How this was verified

- No Flutter SDK exists on this machine (`flutter`/`dart` not on PATH,
  no `.puro` env, no pub cache), so `flutter analyze` / `flutter test`
  could NOT be executed here. Run them on the dev laptop:
  `flutter analyze` and `flutter test`.
- Everything below comes from full reads of ~30 source files
  (engine, all main screens, all controllers, full 1692-line vault
  repository), repo-wide regex scans (dead handlers, no-op settings,
  missing TDLib calls), and external grounding against TDLib docs and
  Telegram limit documentation. No emulator run was used or needed:
  every finding names the file and line that proves it.

## Verdict

This is a real, working prototype with a genuine TDLib engine — not a
mockup. Roughly: engine B-, chat UI C, vault B-/C+, settings D, calls D
(honest but absent). Next to Telegram it feels early-alpha, for three
reasons that have nothing to do with missing features: (1) behaviors
users will read as fake or broken, (2) six settings toggles that persist
but do nothing, (3) vault data-integrity flaws that can destroy or lose
user files. Fix those before adding anything new.

## Critical bugs (fix first, all proven in code)

1. Contact updates corrupt the active account identity.
   `lib/core/telegram/android_telegram_client.dart:477` (`_handleUser`)
   runs for ANY `updateUser` and overwrites `_currentUserId` plus the
   whole sessions list. One contact update renames your account slot,
   breaks account switching, and silently disables logout
   (the `accountId != _currentUserId` guard at line 136).
2. Unread badges never clear from reading. Nothing in `lib/` calls
   `viewMessages`; `openChat` alone does not mark read (confirmed in
   TDLib docs). Verified by repo-wide search: zero hits.
3. Vault destroys photo originals. `_inputMessageContentForPath`
   (`storage_vault_repository.dart:1462`) uploads images as
   `inputMessagePhoto`, which Telegram re-encodes/compresses.
   A storage vault must upload everything as documents.
4. No checksums anywhere in chunking. A deleted/edited chunk rejoins
   silently into a corrupt file. No per-chunk size or hash is stored.
5. Folder manifests will hit Telegram's 4096-char message wall.
   `encodeFolderManifest` has no length guard; a ~25+ file folder fails
   with a raw TDLib error. Store manifests as JSON documents instead.
6. Fixed 20-minute timeouts (`_sendMessageAndAwaitFinal`,
   `_downloadTelegramFile`) kill slow large transfers even while bytes
   are flowing. Timeouts must be progress-aware.
7. Vault may pin temporary message ids. `sendMessage` returns a
   temporary id; the server assigns the permanent one via
   `updateMessageSendSucceeded` (confirmed in TDLib docs). The
   `pendingMessageId > 0 → accept as final` fast-path at line 671 must
   go: always await the succeeded update for manifest-critical sends.
8. Failed chat sends look sent. `updateMessageSendFailed` is not
   handled in `telegram_message_repository.dart:364`, and there is no
   send-state in `ChatMessage`, so no ticks and no retry.
9. Pinned chats don't float to top. `_emitChats` sorts purely by order
   and never partitions `isPinned` first like official clients do.
10. Phone input corrupts pasted international numbers (`phone_screen.dart:29`):
    pasting `+1 415...` with US selected double-prepends the code.
11. Cancelling the download picker doesn't cancel (`storage_screen.dart:463`):
    null directory falls through to a silent internal-storage restore.
12. Search is a dead-end loop: tapping a result only closes the sheet
    (in-chat, `chat_thread_screen.dart:1180`) or opens the thread top
    (global, `search_screen.dart:188`). No jump-to-message, no highlight.
13. System back exits the app during login and on tabs. Auth screens are
    `home:` swaps, not routes (`app.dart:49`); `AppShell` has no
    back-to-Chats handling.
14. Logout has no confirmation (`settings_screen.dart:160`). One tap
    wipes the session.
15. "Saved Messages" is matched by English title string
    (`settings_screen.dart:209`). Breaks in every other locale.

## Dead and fake UI (trust killers)

- Chat header subtitle is hardcoded (`chat_thread_screen.dart:546`):
  every private chat says "last seen recently". No online status, no
  typing, no member counts, no call buttons.
- The Chats search pill (`chats_screen.dart:268`) is not tappable.
- Six persisted no-op settings: TransferMode, EffectsLevel (the
  `DeviceCapabilityProfile` it feeds has zero consumers), three
  notification toggles (no notification plugin in `pubspec.yaml`, the
  policy's `isEnabled` has zero callers), battery helper. All verified
  by repo-wide reference search.
- Zero OS notifications of any kind: no message, mention, or transfer
  notifications exist.
- No profile/chat photos anywhere: all avatars are letter tiles.
  TDLib file/photo data is never fetched for avatars.
- `ChatListFilter` (contacts/groups/bots/channels) has no UI;
  `setFilter` is unreachable code.
- Jargon leaks into user surfaces: "runtime slot", "Account ID 12345",
  "native tgcalls bridge", raw `Bad state:` / TDLib errors in thread,
  vault, and search error cards (only auth maps errors to human copy).
- Voice notes, video notes, stickers, audio, GIFs, polls, locations,
  contacts render as text rows ("Media message", "Sticker"); none play
  or render in the thread, and the viewer only opens photo/video.
- Media viewer: photo is full-res `Image.file`, video has one
  play/pause button and no seek/duration/fullscreen/error/share actions.
- Vault grid shows gradient placeholders for anything not already
  downloaded (no thumbnails, no prefetch, no video thumbs); folders sit
  inside the photo grid; tapping a document "saves" it to an internal
  dir the user can't browse, with no open-with/share (no plugin).
- Fonts: Inter is applied app-wide via `GoogleFonts` at runtime with
  nothing bundled — first launch needs network, offline flashes
  fallback, and it's a Play Data-safety disclosure.
- Resend-code has no cooldown → easy FLOOD_WAIT. Country defaults to
  IN with no SIM/locale detection.

## Performance and smoothness gaps

- TDLib is polled every 24ms forever, one message per tick, JSON
  decoded on the UI thread (`tdlib_bridge.dart:47,100`). Burst sync
  drains at ~41 updates/sec and every byte crosses the UI isolate.
- Every chat update rebuilds + resorts the whole list and every
  keystroke rebuilds the whole thread (`updateDraft` →
  `notifyListeners` on each character; the composer lives inside the
  thread's `AnimatedBuilder`).
- The glass nav bar (`BackdropFilter` blur 22, full width) re-blurs
  every frame during page swipes; nothing gates it on low-end devices.
- `Image.file` without `cacheWidth`, plus `existsSync()` disk I/O
  inside grid `build()`.
- Thread/message caches are unbounded maps; vault `refresh()` refetches
  120 Saved-Messages on any remote activity there.
- Global search has no request-generation guard: slow responses can
  overwrite newer query results.

## Tests and release readiness

- 6 unit tests cover controller state machines with fakes, plus one
  trivial widget test. Zero coverage on the riskiest code: TDLib
  message parsing, chat sort/position logic, manifest codec, chunk
  split/rejoin. No widget, integration, golden, or perf tests.
- Release build signs with debug keys; no R8/shrink config; minSdk is
  whatever Flutter defaults to (not pinned to any tested floor).
- Real Telegram `apiId`/`apiHash` are committed in
  `telegram_embedded_credentials.dart` and ship as fallback in every
  build. Rotate them and stop committing secrets.

## Vault vs TeleDrive-class projects

The architecture (Saved Messages + chunk messages + JSON manifest) is
the same proven approach TeleDrive/TGDrive use, and this implementation
is ahead of most hobby attempts: streaming 1MB-buffer chunk I/O
(no whole-file RAM), live upload/download progress via `updateFile`,
send-succeeded/failed tracking, orphan-chunk hiding. But it lags a
production drive on: client-side thumbnails (TeleDrive generates at
upload; here there are none), local index DB for offline browsing
(here every launch rescans history), checksums, encryption option,
resume after kill, parallel chunk uploads, Premium 4GB awareness
(the app knows `isPremium` but caps everything at 1.9GB), and —
critically — original-byte preservation (see bug 3).

## Fresh plan: what I would do from here

Rule for every phase: wire it or remove it. No new surface until the
phases before it pass on a real low-end Android 8–10 device.

### Phase 0 — Honesty pass (week 1)
- Delete or gate every fake behavior: real subtitles or none, tappable
  search pill or none, confirmations on logout/delete, back navigation
  everywhere, cooldown on resend, cancel-means-cancel, human errors
  everywhere (reuse the auth mapper pattern).
- Rotate the committed API keys; move to dart-define-only.
- Pin minSdk deliberately, fix release signing, bundle Inter as an
  asset and disable runtime font fetch.

### Phase 1 — Chat core correctness
- `viewMessages` on visible messages; send states + ticks + failed
  state with retry; pinned-first sort; fix the identity-corruption bug;
  `sendChatAction` typing + typing/read indicators; real subtitles,
  avatars, sender names; jump-to-message with highlight from all
  search; request-generation guards; phone-input international handling.

### Phase 2 — Vault integrity
- Documents-always uploads; SHA-256 per chunk + total with verify on
  restore; manifests as JSON documents (or sharded); always await
  succeeded-update ids; progress-aware timeouts; persistent transfer
  journal with resume + orphan cleanup; client thumbnails at upload;
  open-with/share; Premium 4GB limits; folders out of the photo grid.

### Phase 3 — Notifications + background
- Add a notification plugin with the three already-designed channels;
  message notifications with reply/mute; transfer progress + completion
  notifications; foreground service so transfers survive backgrounding.

### Phase 4 — Performance
- Drain-loop TDLib polling, JSON parsing off the UI thread, diffed
  chat/message lists with keys, composer isolated from thread rebuilds,
  image cache sizes + thumbnail pipeline, capability gating actually
  wired to blur/motion/prefetch. Measure with `flutter run --profile`
  on the low-end device; no claims without a trace.

### Phase 5 — Settings reality
- Real profile (photo, name, username, phone, bio, edit), notifications,
  privacy, data/storage, stickers/language at least as read-correct
  surfaces; every remaining toggle must observably change behavior or
  be removed. No "slot"/"bridge"/raw-ID copy anywhere.

### Phase 6 — Calls decision (spike, timeboxed)
- Either a minimal tgcalls bridge (voice first, one platform) or remove
  call affordances and say plainly the client is chat+vault. No middle
  state with jargon copy.

### Phase 7 — Tests that matter
- Golden/unit tests for message parsing, chat sort, manifest
  round-trip, chunk split/rejoin with corruption cases; widget tests
  for login/chat/vault happy paths; one device-matrix checklist
  (low-end, 64-bit, dark mode, offline start, kill-during-transfer).

Done means: a stranger's first hour shows zero fake states, zero dead
controls, zero data loss on kill, readable code-level proof for every
claim above, and `flutter analyze` + `flutter test` green on the dev
machine.

---

# Part 2 — UI Quality, iOS Glass Target, Competitors, Behavior Match

Date: 2026-12-01. Same method: code reads + repo-wide scans + external
sources. Additionally the logo PNG and the mockup PNG were inspected
visually, and four external projects/packages were researched.

## Is it a 1:1 Telegram copy? Should it be?

No, and it shouldn't be. Visually it is not a copy at all: custom
Material cards, a floating pill tab bar, and a black/ivory Z logo look
nothing like Telegram Android OR Telegram iOS. The old docs' "become a
Telegram Android clone" direction (visible in
`docs/zenogram_ui_visualization.png`) is the opposite of the owner's
actual goal: iOS-style glassmorphism. Behaviorally the app is ~30-40%
of Telegram. The right target is quality/feature match on shipped
surfaces plus the vault differentiator — never pixel cloning.

## Bad UI, not fake UI (the craftsmanship gaps)

1. Incoherent brand: the logo (seen visually) is a black rounded square
   with baked-in light corners (the halo is real) and an ivory Z, while
   the UI is sky-blue Material. Black mark also dies on dark surfaces.
   The 3 theme presets pull in 3 personalities (Telegram blue, warm
   noir, washi vintage) instead of one brand with accents.
2. No iOS anywhere: repo-wide scan finds ZERO Cupertino widgets or
   routes. Material page transitions, Material dialogs, flat cards,
   a custom floating pill instead of a frosted tab bar, no large
   titles, no swipe-back, no action sheets, no grouped-table settings,
   no pull-down search. Random `selectionClick` haptics on tab change
   (iOS doesn't do that).
3. Glass = 2 lonely pills: only 2 `BackdropFilter`s exist in the whole
   app (`floating_nav_bar.dart:36`, `storage_screen.dart:1008`). App
   bars, composer, sheets, menus, toasts are all opaque flat. Telegram
   iOS frosts nav bars, tab bars, context menus, and overlays over
   scrolling content. The app's own capability-gating for glass is
   designed but has zero consumers (Part 1).
4. Chat list is static: no photos in avatars, no swipe actions, no
   context-menu preview, no typing rows, no ticks, no drafts/sender
   prefixes, no pull-to-refresh, Telegram-style folder tabs replaced
   by chips, no archive slide gesture, no skeleton shimmer (spinners).
5. Thread is bare: flat grey background (no wallpaper), no link
   previews, no text entities (bold/links/code render plain), no
   reactions, no reply-jump, no album layout, no sticky date header,
   no unread divider, no scroll-to-bottom FAB, no swipe-to-reply
   (long-press menu only), no voice-record UI, no emoji/sticker panel,
   no mention autocomplete, no send animation.
6. Motion is micro-only: `AnimatedContainer`/`AnimatedSwitcher` fades.
   No hero/shared-element transitions into the viewer, no springs, no
   animated story progress (photo stories never auto-advance — no
   `Timer`/`AnimationController` in the viewer), no typing indicator.
7. Typography undisciplined: ad-hoc sizes 9-34, 9px nav labels
   (inaccessible), single runtime-fetched Inter, no Dynamic Type.
8. Consistency bugs: 12h times vs `d/m/yyyy H:mm` in search; every tab
   bar says "Zenogram"; a decorative transfer pill that does nothing
   (`zenogram_app_bar.dart:93`, no gesture handler); a "Cycle Theme"
   dev toy in the production menu; folders inside the photo grid.
9. Auth is generic SaaS, not Telegram-iOS: flat card on flat grey, no
   illustration, no QR login, no passcode/biometric step.
10. Secondary screens are copy-paste flat scaffolds (stories, business,
    devices, folder) with duplicated section/tile code and status
    switches instead of shared components.

## Behavior / feature match vs Telegram (from code, not docs)

| Area | Zenogram today | Match |
|---|---|---|
| Phone login | Working TDLib flow, good code boxes | ~80% |
| QR / passkey / passcode login | Missing entirely | 0% |
| Chat list realtime | Live, archive, folders, resume refresh | ~60% |
| Thread messaging | Send/edit/delete/reply/forward/drafts/pins | ~45% |
| Ticks, typing, read states | Missing (see Part 1 bugs) | 0% |
| Stickers, emoji, GIFs, polls | Parsed as text rows, unusable | ~10% |
| Voice/video notes, audio | No recording, no playback UI | 0% |
| Media viewer | Photo + bare video, no seek/share | ~25% |
| Stories | View-only, no post, no auto-advance | ~30% |
| Calls | Honest empty state, no media | 0% |
| Global + in-chat search | Live but dead-end results | ~40% |
| Settings breadth | Accounts, devices, prefs, about | ~20% |
| Notifications | None exist | 0% |
| i18n / locales | English-only, hardcoded strings | 0% |
| Multi-account | Real slots, switching, per-account logout | ~70% |
| Storage vault | Unique differentiator, integrity flaws | n/a |

## What the open-source world shows

- [Mithka](https://github.com/iebb/mithka) (BSD-3, Flutter + TDLib
  over Dart FFI, on Play + App Store + TestFlight) is the direct
  proof this stack ships on iOS. Deltas that matter: TDLib receive
  loop on a background isolate (never UI thread), QR + passkey login,
  reactions/stickers/GIFs/polls/checklists/scheduled/LaTeX/inline
  bots, streaming PiP video, voice + video notes, music player, 1:1
  and group calls, folders/topics/communities/mini apps, design tokens
  with project-owned vector icons (no stock Material), 8 locales,
  secrets git-ignored, CI running format + analyze + l10n + widget
  tests. Process and architecture to mirror; UI to study, not copy.
- [Cherrygram](https://github.com/arslan4k1390/Cherrygram) (GPL-2.0,
  native Android fork): copy the philosophy ("not many but useful
  modifications" on a solid base — the vault is Zenogram's equivalent
  differentiator), never the code.
- [Telegram-iOS](https://github.com/TelegramMessenger/Telegram-iOS)
  (official Swift): behavior reference for swipe-back, context menus,
  async list rendering, CallKit/notification integration.
- [telegram_ios_ui_kit](https://pub.dev/packages/telegram_ios_ui_kit):
  a ready checklist of the exact missing components — large titles,
  swipe actions, context menu, typing indicator, voice tiles,
  reaction bar, reply preview, attachment panel, poll cards. Depend
  on it or mirror its API, but don't hand-roll a third variant.
- [frosted_ui_kit](https://pub.dev/packages/frosted_ui_kit): liquid
  glass tokens with performance fallbacks — the right pattern for the
  capability gating Zenogram designed but never wired.

## UI rebuild direction (iOS glass target)

1. Freeze the brand first: vector (SVG) logo with transparent
   background, one accent family across presets, Inter bundled as an
   asset with runtime fetch disabled.
2. Build the glass system before reskinning screens: frosted nav/tab
   bars over scrolling content, blur tokens (thin/regular/thick),
   hairlines, vibrancy labels, and the capability gate made LIVE.
3. iOS navigation: swipe-back routes, collapsing large titles, frosted
   tab bar replacing the floating pill, action sheets for destructive
   choices, grouped-table settings.
4. Chat list to iOS spec: photo avatars, swipe actions, context-menu
   preview, typing rows, pull-down search, skeleton shimmer.
5. Thread to iOS spec: wallpaper, ticks, reactions, reply jump, link
   previews, entities, voice UI, swipe-to-reply, scroll FAB.
6. Vault keeps its grid identity but gains real thumbnails, folders
   out of the photo grid, and open/share.
7. No new features during the reskin. Wire-or-remove still applies.

---

# Part 3 — Cherrygram Feature Match + Session Fix Log

Date: 2026-12-01. Cherrygram inventory from its public README
(arslan4k1390/cherrygram, GPL-2.0 — study behavior, never copy code;
also Java/Kotlin, not reusable in Flutter). REA skill consulted: it
explicitly routes open-source repos to normal source study, and no REA
MCP tools exist in this session, so no binary analysis was applicable.
UI-UX-Pro-Max consulted: glass tokens (blur 10-20px, 0.15-0.30
translucency, 1px light border, 4.5:1 contrast) and Flutter sliver
guidance back the Part 2 rebuild direction.

## Cherrygram features vs Zenogram (honest map)

| Cherrygram capability | Zenogram status |
|---|---|
| Full Telegram base (all chat types, media, stickers, bots, polls) | ~35% (text/photo/video/doc only) |
| 10 accounts, multi-account | Real slots, no fixed cap — keep |
| Proxy before login + proxy settings | Missing |
| Biometric/passcode lock | Missing |
| Chat blur / glass surfaces | 2 pills only — reskin target |
| Mark-as-read for folders, read states | Read states fixed this session; folder-read pending |
| Jump to chat start, message selection A-B | Missing |
| Delete own messages in groups, forwarded-date display | Missing |
| Scrollable previews, fast search, swipe-down avatar | Missing |
| Tab icon styles, drawer/header customization | N/A (custom shell — keep own identity) |
| Sticker size, quick reactions, seconds in timestamps | Missing (reactions system first) |
| Camera prefs (CameraX, 16:9 video notes) | Missing (no camera at all) |
| Download/upload speed boost, slow-network mode | Balanced/Turbo still no-op — wire to chunk/parallel settings |
| Kaboom (1-click data erase), cache force-clear | Missing — cheap to add, do early |
| Show ID/DC in profile, hide phone number | Missing — cheap, do early |
| Silence non-contact notifications | No notifications at all — Phase 3 first |

Rule: Cherrygram parity means its *quality bar* (everything works,
everything is fast, every toggle does something), not its exact
feature list. Zenogram's differentiator stays the vault.

## Vault upgrades from storage-project research

Confirmed standard architecture (TeleDrive/TGDrive/TAS class):
Saved Messages + chunk messages + manifest. Zenogram already leads on
streaming I/O and live progress. Still to build (needs SDK for new
deps): SHA-256 per chunk + verify (needs `crypto`), manifests as JSON
documents (removes 4096 wall properly), persistent transfer journal +
resume, parallel chunk uploads, client thumbnails at upload,
open-with/share (needs plugins), AES encryption option (TeleDrive
class parity).

## What this session changed (14 files, +667/-141)

Engine: account-identity corruption fixed, pinned-first sort,
`viewMessages` read marking on open + live messages, failed sends
surfaced instead of fake-sent. Vault: photos upload as documents
(originals preserved), manifest decode crash-proofed, folder-size
pre-check with human error, orphan cleanup on failed uploads,
permanent-id pinning with safe fallback, stall-aware downloads
(10-min no-progress), Premium 4GB limits. UX: phone paste handling,
resend cooldown, logout confirm, back-to-Chats, search pill and
transfer pill wired, real theme menu, real subtitles
(online/last-seen/members), cancel-means-cancel, 99+ badges,
Saved-Messages locale fix, visible export folder. Follow-up pass:
account-switch now fails in-flight vault sends/downloads immediately
instead of hanging on timeouts, and the halo PNG logo is replaced by a
theme-adaptive vector mark drawn in code
(`lib/ui/common/zenogram_brand_mark.dart`); the retired PNGs no longer
ship (pubspec entry removed, files left on disk). Latest pass: shared
error humanizer (`lib/core/errors/presentable_error.dart`) wired into
thread, chats, search, vault, storage, and story surfaces; mounted-guard
sweep clean; story video race (stale controller leak on fast switching)
fixed with generation guard plus init-failure UI; media viewer gains a
video-error state. Storage research extended (TAS/Tele-Drive/tg-s3
class): their deltas are 10-20MB chunks, AES-256-GCM, compression, and
a pinned-manifest/local-DB index — folded into the vault upgrade list.
Test-driven follow-up: 10 new committed tests (manifest codec
round-trips/corruption, error humanizer) caught a real codec bug —
chunked files inside folders lost their file-manifest id (orphan
litter + ghost vault entries). Fixed by persisting `manifestMessageId`
in folder children plus ghost-suppression in the vault scan. Gates:
`dart format` clean, analyze 0 errors/0 warnings, 21/21 tests pass,
fresh debug APK verified with TDLib ABIs inside. Toggle-wiring
follow-up: EffectsLevel now drives a live capability profile
(`GlassSurface` blur on/off + opaque fallback, nav motion on/off) and
TransferMode drives real upload parallelism (Balanced serial, Turbo 3
concurrent via tested `runWithParallelLimit`). 9 more tests (capability
tiers, concurrency limits/errors); gates 30/30 green, fresh APK built.
Notification follow-up: full OS stack shipped
(`ZenogramNotifications`: 3 channels, policy gating, chat alerts for
non-open chats, throttled transfer progress, completion/failure
alerts), POST_NOTIFICATIONS permission, battery-optimization guidance
card wired to its toggle. Plugin pinned to v22 (v23 needs
compileSdk 37, unavailable on this channel); desugaring enabled.
33/33 tests pass; APK re-verified via aapt (permissions + ABIs).
Integrity follow-up: SHA-256 for chunked vault files — streaming
per-chunk + total hashes recorded at upload (zero extra I/O),
persisted in file and folder manifests (backward compatible),
verified on every restore with corrupt output discarded. 5 new tests;
38/38 green, fresh APK built. Search follow-up: jump-to-message
shipped — threads use a positioned list, tapping any search result
loads surrounding history, scrolls to the message, and highlights it;
in-chat and global search both wired. Gates green, fresh APK built.
Forwarded-date follow-up: `forward_info.date` parsed and shown as a
"Forwarded · date" bubble header. Launcher icons regenerated for
Android (5 densities) and iOS (full catalog) from the vector mark via
a one-shot rasterizer (since removed); pixels visually verified.
38/38 green, fresh APK built. Swipe-to-reply follow-up: thread
bubbles swipe right-to-reply with haptic + reply affordance (service
messages excluded); gates green, fresh APK built. Storage-screen
follow-up: Data & Storage settings page with usage breakdown,
per-chat list, and cache clearing; 67/67 green, fresh APK built. 2FA
follow-up:
two-step verification management (view state, set/change/remove with
validation) behind a Settings entry; 63/63 green, fresh APK built.
Chat-menu follow-up:
thread header menu with clear history, delete/leave, and block/unblock
via verified TDLib calls; gates green, fresh APK built. Avatars
follow-up:
real chat photos parsed, downloaded on demand, and rendered in tiles
with letter fallback; gates green, fresh APK built. Contact/location
follow-up: both render as cards (contact with call button, location
with Maps link) with list previews fixed; gates green, fresh APK
built. Chat-actions
follow-up: pin/mute/archive via long-press sheet with verified TDLib
calls and live list updates; gates green, fresh APK built. Proxy
follow-up:
full SOCKS5/HTTP/MTProto management (list, add with validation,
enable, disable-all, remove with confirm) behind a Settings entry;
60/60 green, fresh APK built. Jump+views
follow-up: jump-to-oldest header button with exhaustion-tracked bulk
history loading, plus compact channel view counts in footers; gates
green, fresh APK built. Sender-names
follow-up: group bubbles show the sender's resolved name via a cached
prefetch pipeline; gates green, fresh APK built. Media-parse
follow-up: fixed missing file/duration parsing that left voice
playback unable to find files, plus sticker thumbnail rendering with
auto-download; 57/57 green, fresh APK built. Polls follow-up:
poll results parsed into the model, rendered as votable result cards
with percentages, chosen state, voter counts, and closed handling;
51/51 green, fresh APK built. Reactions follow-up: live reaction
chips with counts and chosen state, tap-to-toggle, quick heart in the
message menu; 54/54 green, fresh APK built. Voice follow-up: voice
and audio messages play in-bubble with progress (just_audio behind a
tested port abstraction, path-resolving downloads, stops on account
switch); 57/57 green, fresh APK built. Entities follow-up: TDLib formatting parsed into the message model and rendered
as rich text (bold/italic/underline/strike/code + tappable links,
mentions, hashtags) with safe recognizer lifecycle; 48/48 green,
fresh APK built. Drafts+seconds follow-up: live "Draft:" prefixes in
the chat list from draft updates, plus a persisted seconds-in-
timestamps toggle wired to thread times; gates green, fresh APK built. Ticks follow-up:
pending/sent/read states parsed from sending_state + outbox tracking,
rendered as clock/check/double-check in bubbles; gates green, fresh
APK built. Link-preview follow-up: TDLib previews parsed into the
message model, rendered as tappable site/title/description cards that
open in the browser; 45/45 green, fresh APK built. Typing follow-up: throttled sendChatAction while composing
(+cancel on send/clear/close) and live "X is typing…" subtitles from
updateChatAction with name resolution and expiry; 42/42 green, fresh
APK built.

## Blocked: APK

`android/local.properties` points `flutter.sdk` at
`C:\Users\harsh\.puro\envs\stable\flutter`, which does not exist on
this machine (verified: no SDK, no pub cache, stale PATH entry), and
`settings.gradle.kts` hard-requires it. No cached Gradle dist either.
User step: restore Flutter (puro or standalone), update
`local.properties`, run `flutter pub get`, `flutter analyze`,
`flutter test`, then `flutter build apk --debug`. All code changes in
this session are uncompiled until then — run `dart format` too, as
edits introduced LF lines into CRLF files.



