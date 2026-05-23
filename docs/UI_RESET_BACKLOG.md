# Zenogram UI Reset Backlog

This file locks down the Android-first UI reset that must be completed before later feature slice work continues.

## Baseline Rule

- Android is the only active UI reference platform right now.
- The visual and wording baseline is the current official Telegram Android app.
- Zenogram should stay very close to Telegram for:
  - auth flow
  - chats
  - search
  - settings
  - wording and descriptions
- Zenogram custom work should extend that baseline, not replace it.
- The custom `Storage` tab is the main intentional extension and should look like Telegram plus a vault layer, not like a separate application.

## Current Blocking Problems

- The current visualization does not match Telegram closely enough.
- The current splash handling is rejected.
- The current logo assets are rejected because of the visible white border/halo.
- The current login flow is rejected.
- The code-entry step is rejected.
- The current country picker is rejected because it only contains a few hard-coded entries.
- The current boot and error states are rejected because they expose developer-style messaging instead of product-quality UX.

## Android Auth Rules

- Start with a Telegram-style Android entry surface.
- The first screen must establish brand hierarchy immediately:
  - circular Zenogram mark
  - app name under the mark
  - restrained helper copy lower on the screen
- Phone number entry must look and behave like Telegram's Android flow.
- Country selection must be complete and searchable.
- Code verification must use segmented blocks, not a generic single text field.
- Successful code-entry feedback should feel explicit and polished.
- Password entry must follow the same Android Telegram hierarchy and tone.
- Auth copy must stay short, professional, and calm.
- Do not place loud or redundant copy near the primary action area.
- Login guidance such as "log in with your Telegram number" should be supporting copy, not the headline.

## Root Shell Rules

- Keep the product's required root tabs:
  - `Settings`
  - `Chats`
  - `Search`
  - `Storage`
- Even with those custom tabs, the visual styling should remain Telegram-faithful.
- Spacing, iconography, list density, headers, secondary labels, switches, and action rows should read like Telegram Android first.
- Descriptions should stay short and professional. No overloaded explanatory copy inside the UI.

## Storage Rules

- Storage must inherit the Telegram Android design language.
- The media grid should feel integrated into Telegram rather than designed as an unrelated gallery app.
- Date-grouping remains required.
- Media stays in the upper grid.
- Documents and files stay in the lower list.
- Folder uploads and folder browsing remain required.
- The main call to action should be a clean `Upload` action, not explanatory text about Saved Messages.
- Avoid verbose instructional copy on the main storage surface.
- Saved Messages is an implementation detail, not the product headline of the storage UI.

## Chat Header Rules

- Chat threads must reserve space for `Call` and `Video` actions in the top bar.
- Header density, icon size, and action placement should follow Telegram Android closely.
- If a feature is capability-gated, the UI should still be planned around the final layout rather than omitting the affordance entirely during design.

## Navigation And Input Wiring

- Android system back behavior must be defined for every auth and root surface before implementation.
- App-bar back arrows and Android back should resolve to the same destination model.
- Tab changes should preserve scroll and local state unless the flow explicitly resets.
- Search focus, keyboard dismissal, and return transitions must be defined.
- OTP entry must define keyboard behavior, auto-advance, delete-back, paste handling, and completion feedback.
- Nested settings pages must have explicit parent/child navigation rules.
- Deep-link and restore-entry behavior must map to the same screen hierarchy instead of using special-case UI states.

## Copy Rules

- Use Telegram-style concise product wording as the baseline.
- Explanatory text should appear only where it helps a decision or prevents a mistake.
- Avoid placeholder, debug-style, or developer-facing text in any primary surface.

## Visualization Scope

The approved Android-only visualization must include:
- Start / phone login
- Code verification
- Two-step password
- Chats home
- Chat thread
- Search
- Storage vault
- Vault folder view
- Settings home
- Zenogram Preferences
- Appearance
- Calls and Streams
- Stories
- Business
- Linked Devices

## Technical Follow-Up After Approval

- Replace the current auth UI in [phone_screen.dart](C:/Users/harsh/OneDrive/Documents/open%20source%20apps/zenogram/lib/ui/auth/phone_screen.dart)
- Replace the current auth UI in [code_screen.dart](C:/Users/harsh/OneDrive/Documents/open%20source%20apps/zenogram/lib/ui/auth/code_screen.dart)
- Replace the current auth UI in [password_screen.dart](C:/Users/harsh/OneDrive/Documents/open%20source%20apps/zenogram/lib/ui/auth/password_screen.dart)
- Replace the current state entry surfaces in [app.dart](C:/Users/harsh/OneDrive/Documents/open%20source%20apps/zenogram/lib/app.dart)
- Replace the current branding assets in [assets/branding](C:/Users/harsh/OneDrive/Documents/open%20source%20apps/zenogram/assets/branding)
- Rework shell presentation in [floating_nav_bar.dart](C:/Users/harsh/OneDrive/Documents/open%20source%20apps/zenogram/lib/ui/shell/widgets/floating_nav_bar.dart)
- Rework the root shell and navigation behavior in [shell_scaffold.dart](C:/Users/harsh/OneDrive/Documents/open%20source%20apps/zenogram/lib/ui/shell/shell_scaffold.dart)
- Rework the storage landing surface in [storage_screen.dart](C:/Users/harsh/OneDrive/Documents/open%20source%20apps/zenogram/lib/ui/storage/storage_screen.dart)
- Rework chat headers and thread actions in [chat_thread_screen.dart](C:/Users/harsh/OneDrive/Documents/open%20source%20apps/zenogram/lib/ui/chat/chat_thread_screen.dart)
