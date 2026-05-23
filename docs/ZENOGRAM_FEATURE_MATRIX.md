# Zenogram Feature Matrix

This matrix defines what Zenogram must ship and how it is categorized.

Legend:
- `P0`: required for baseline product
- `P1`: required soon after baseline
- `P2`: optional after core parity

## Telegram Base Parity

| Area | Feature | Priority | Notes |
| --- | --- | --- | --- |
| Auth | Phone login | P0 | Real TDLib auth flow |
| Auth | QR login | P1 | If supported cleanly in target flow |
| Accounts | Multi-account | P0 | Real account switching |
| Accounts | Linked devices / active sessions | P0 | Full settings surface |
| Chats | Chat list | P0 | Real-time sync |
| Chats | Archive | P0 | Standard Telegram behavior |
| Chats | Chat folders | P0 | Includes management UI |
| Chats | Topics / forum chats | P1 | Required for parity |
| Messages | Send/edit/delete/reply/forward | P0 | Core messaging actions |
| Messages | Pinned messages | P0 | Chat and channel support |
| Messages | Scheduled messages | P1 | Included in parity pass |
| Messages | Drafts | P0 | Persist and restore |
| Messages | Reactions | P0 | Standard Telegram reactions |
| Messages | Polls/quizzes | P1 | Native support path |
| Media | Photos/videos/files/audio/GIFs | P0 | Full media pipeline |
| Media | Voice notes | P0 | Record, send, play |
| Media | Video notes | P1 | Requires camera/media integration |
| Media | Stickers/emoji packs | P1 | Standard Telegram surface |
| Search | Global search | P0 | chats/messages/media |
| Search | In-chat search | P0 | filters and highlights |
| Calls | Voice calls | P1 | `tgcalls` integration |
| Calls | Video calls | P1 | `tgcalls` integration |
| Calls | Group calls / live streams | P1 | Telegram parity target |
| Stories | View/create/manage stories | P1 | Supported where API allows |
| Business | Business settings/features | P1 | Respect account entitlements |
| Bots | Bots and inline keyboards | P0 | No dead bot surfaces |
| Privacy | Passcode/biometrics | P0 | Platform-specific adapters |
| Privacy | Privacy/security controls | P0 | Sessions, blocked users, etc. |
| Notifications | Chat notifications | P0 | Full categories/settings |
| Downloads | Download manager | P1 | Separate from vault transfers |

## Zenogram Storage Vault

| Area | Feature | Priority | Notes |
| --- | --- | --- | --- |
| Vault | Saved Messages as storage backend | P0 | Core product concept |
| Vault | Photos/videos grid | P0 | Google Photos-like grouping |
| Vault | Documents/files list | P0 | Below media section |
| Vault | Date grouping | P0 | Same-day sections |
| Vault | Folder upload | P0 | Preserve folder tree |
| Vault | Folder display in grid/list | P0 | Open into folder view |
| Vault | Large-file chunk split | P0 | For files above Telegram upload limit |
| Vault | Chunk manifest and rejoin | P0 | Download/restore correctness |
| Vault | Upload queue | P0 | Persistent progress |
| Vault | Download queue | P0 | Persistent progress |
| Vault | Transfer history | P1 | Status/error/retry details |
| Vault | Direct media viewing | P0 | Reuse in-app media viewer |
| Vault | File preview/open | P1 | Where supported |
| Vault | Selective download | P0 | User picks files/folders |
| Vault | Vault search/filter | P1 | Name/date/type |
| Vault | Background continuation | P1 | Platform-limited behavior |

## Zenogram Preferences

Cherrygram-inspired features are grouped here only if they have a real implementation path and fit Zenogram.

| Section | Feature Group | Priority | Notes |
| --- | --- | --- | --- |
| Appearance | Theme presets | P0 | Telegram refined, Ivory Noir, Washi Vermilion, future custom themes |
| Appearance | Icon packs / app icon variants | P1 | Platform capability dependent |
| Appearance | Tab appearance and shell behavior | P0 | Connected motion, nav pill, visual tuning |
| Appearance | Adaptive blur/performance mode | P0 | Premium but scalable |
| Chats | Chat shortcuts and chat behavior tweaks | P1 | Only useful, real features |
| Messages | Message menu customization | P1 | If wired to real actions |
| Messages | Slide/double-tap action prefs | P1 | Real behavior only |
| Folders & Tabs | Main tab order/visibility | P0 | App shell level |
| Camera & Media | Camera provider and media controls | P1 | Platform-specific |
| Privacy Extras | Archive/chat access protections | P1 | Biometric or passcode gating |
| Storage Vault | Vault sorting, grouping, restore behavior | P0 | Zenogram-specific |
| Transfers | Balanced/Turbo | P0 | Real network/worker behavior |
| Transfers | Download path selection | P1 | Desktop and Android where supported |
| Performance & Battery | Battery optimization helper | P0 | Especially Android |
| Performance & Battery | Thermal fallback rules | P1 | Auto downgrade to Balanced |
| Advanced | Debug/logging/dev utilities | P2 | Non-production or hidden |

## Settings Map

## Outer Settings

These remain standard Telegram-style sections:
- Profile
- Saved Messages
- Devices
- Chat Folders
- Notifications and Sounds
- Privacy and Security
- Data and Storage
- Appearance
- Calls
- Stories
- Business
- Language
- Stickers and Emoji
- Help / About
- `Zenogram Preferences`

## Zenogram Preferences

### Appearance
- Theme preset
- Theme mode
- Accent tuning
- Icon pack selection
- App icon variant selection
- Glass intensity profile
- Reduced effects mode
- Tab/nav visual tuning

### Chats
- Chat shortcuts
- Saved Messages custom layout behavior
- chat title and toolbar options
- swipe behavior extras
- unread sorting extras

### Messages
- message menu item visibility
- compact/full menu layout
- slide actions
- double-tap actions
- media sizing prefs
- forwarding/share convenience options

### Storage Vault
- default vault sort/group mode
- media grid density
- folder display style
- chunk size strategy
- restore/download behavior
- transfer retry policy

### Transfers
- `Balanced` / `Turbo`
- concurrent transfer limits
- Wi-Fi/mobile rules
- upload/download notification preferences
- download path selection where supported

### Folders and Tabs
- tab order
- tab visibility
- default open tab
- search surface placement

### Camera and Media
- camera provider
- aspect ratio
- stabilization
- quality/fps options
- video-note capture preferences

### Privacy Extras
- extra biometric gates
- archive protection
- hide archive or sensitive vault surfaces
- extra telemetry/privacy toggles

### Performance and Battery
- battery optimization request helper
- background transfer policy
- heat safeguard
- reduce effects on low-end devices
- cache budget presets

### Advanced
- export logs
- diagnostics
- storage manifest tools
- non-production experiments

## Notifications Model

Zenogram must maintain separate notification behavior for:
- chats and calls
- storage uploads/downloads
- transfer completion/failure

Rules:
- user can silence normal chat notifications without losing storage progress notifications
- transfer notifications must support progress
- completion/failure notifications must be actionable where supported

## Acceptance Criteria

This matrix is only satisfied when:
- every listed `P0` item is implemented or explicitly marked blocked by platform/API constraints
- every visible preference changes real behavior or is disabled with a clear explanation
- notification separation works in practice
- low-end device performance remains acceptable
