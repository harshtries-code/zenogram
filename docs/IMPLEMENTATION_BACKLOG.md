# Zenogram Implementation Backlog

This backlog converts the build contract into executable slices.

## Current Execution Reset

Status: in progress

This reset blocks later slice progression until the Android UI baseline is accepted.

Scope:
- Android-only UI visualization reset
- Telegram-faithful Android auth redesign
- Telegram-faithful Android chats, settings, search, and storage redesign
- logo and launch cleanup
- product copy cleanup for boot, auth, and error states
- auth landing hierarchy redesign around logo, app name, and restrained supporting copy
- storage surface cleanup around a single premium `Upload` action
- chat-header layout update to include call and video affordances
- Android navigation, back-stack, and input-wiring contract before screen rewrites
- Android login reliability validation after the redesign

Acceptance:
- Android login matches Telegram's structure and quality bar closely
- code entry uses segmented blocks instead of placeholder-style single-field entry
- country selection is complete and searchable
- chats, settings, search, and storage feel visually native to the same Telegram-inspired system
- auth entry establishes premium brand hierarchy instead of a plain text-first layout
- storage landing uses concise premium actions and avoids implementation-detail copy
- chat threads expose the intended header action layout for call and video paths
- back navigation and keyboard/input behavior are consistent across auth, tabs, and nested settings
- no developer-facing loading or error copy is visible in the normal user path
- later slice work resumes only after this gate is approved

## Foundation Slice

Status: complete

Scope:
- app bootstrap
- persisted app settings registry
- theme and transfer preferences persistence
- navigation destination model
- device capability profile
- notification policy boundaries
- Telegram integration interfaces

Acceptance:
- settings survive app restart
- theme mode and preset are backed by real persistence
- transfer mode is modeled in app settings
- core boundaries compile cleanly

## Slice 1. Accounts and Auth

Scope:
- TDLib bootstrap
- auth state machine
- phone login
- account session restore
- multi-account data model

Status:
- complete in code
- implemented with a multi-slot TDLib runtime manager, persisted active-slot restore, real add-account flow, live account switching, account-scoped logout, Android transport bootstrap, auth routing, phone/code/password login UI, linked devices management, session capability toggles, connected websites management, and inactive-session TTL controls
- automated verification passed with `flutter analyze` and `flutter test`, including runtime-manager switching/logout coverage
- final device validation is still required before release, but the slice is no longer blocked by placeholder account switching

Acceptance:
- login and restore work after app restart
- logout clears only the selected account session
- no auth button is a dead control

## Slice 2. Core Chat Client

Scope:
- chat list
- archive
- folders
- chat screen
- send/edit/delete/reply/forward
- real-time updates and resume correctness

Status:
- complete in code
- implemented with live TDLib-backed chat list, archive and folder filtering, chat thread screen, send/edit/delete/reply/forward actions, and app-resume chat refresh hooks
- automated verification passed with `flutter analyze` and `flutter test`
- Android debug APK compilation passed after moving Gradle build output off the `D:` drive
- final live-account verification on a real Android device is still required before release, but the slice is no longer blocked by placeholder transport code

Acceptance:
- chats update live without delayed catch-up behavior
- reopen after background resume shows current state
- all chat actions are wired

## Slice 3. Search and Media

Scope:
- global search
- in-chat search
- media viewer/player
- attachment flows
- drafts and pinned messages

Status:
- complete in code
- implemented with live global chat/message search, in-chat search sheets, attachment sending for photos/videos/files, media viewer/player surfaces, Telegram-backed draft persistence, and pinned-message loading in chat threads
- automated verification passed with `flutter analyze` and `flutter test`
- Android debug APK compilation passed with the Slice 3 dependency set
- final device-level validation is still required for real attachment picking, TDLib media downloads, and playback on Android hardware

Acceptance:
- search surfaces are connected to live repositories instead of static placeholders
- chat drafts persist through the Telegram draft pipeline
- pinned-message preview is loaded from Telegram in chat threads
- attachment actions send real files instead of dead buttons

## Slice 4. Calls, Stories, Business

Scope:
- voice calls
- video calls
- group calls/live streams
- stories
- business surfaces

Status:
- in progress
- stories are implemented with live active-story loading, viewer navigation, media download, and photo/video playback
- business is implemented with feature loading, connected bot visibility, business chat-link creation, deletion, and clipboard actions
- calls now implement live direct-call state monitoring, call ending, video chat creation, RTMP credential loading, invite-link loading, and group-call ending for manageable streams
- direct peer call audio and video media are still blocked by the missing native `tgcalls` bridge, so this slice cannot be marked complete yet

Acceptance:
- stories load from live Telegram state and open in a working viewer
- business controls perform real Telegram actions instead of placeholder navigation
- live-stream controls expose real TDLib management actions
- unsupported direct call media behavior remains capability-gated instead of pretending to work

## Slice 5. Storage Vault

Scope:
- saved messages vault index
- media grid
- file list
- folder upload
- large-file chunk split/rejoin
- vault restore/download

Status:
- complete in code
- implemented with a Saved Messages vault repository, live media-grid and file-list UI, folder manifests, streaming chunk split/rejoin for large files, folder-tree preservation, in-app transfer progress, selection/download/delete actions, and nested folder browsing
- automated verification passed with `flutter analyze` and `flutter test`
- Android device validation is still required for real Telegram uploads, chunked restores, and filesystem picker behavior on hardware

Acceptance:
- large files do not require whole-file memory loading
- vault progress is visible in-app
- folders preserve tree structure

## Slice 6. Transfers and Notifications

Scope:
- upload/download queue engine
- balanced/turbo modes
- separate transfer notification categories
- progress/completion/failure notifications
- battery/thermal-aware fallbacks

Acceptance:
- transfer notifications can remain on while chat notifications are off
- background transfer behavior follows platform limits
- turbo can be disabled or downgraded safely under constraints

## Slice 7. Zenogram Preferences

Scope:
- Appearance
- Chats
- Messages
- Storage Vault
- Transfers
- Folders and Tabs
- Camera and Media
- Privacy Extras
- Performance and Battery

Acceptance:
- every visible preference changes real behavior
- unsupported preferences are hidden or clearly capability-gated

## Slice 8. Adaptive Polish

Scope:
- premium motion refinement
- low-end capability fallbacks
- tablet/desktop adaptation
- keyboard shortcuts and accessibility passes

## Slice 9. Hardening

Scope:
- regression suite
- Android 8 validation
- low-memory validation
- transfer recovery tests
- release checklist
