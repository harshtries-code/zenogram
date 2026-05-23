# Zenogram

Zenogram is a multiplatform Telegram client built in Flutter with a premium UI layer and a first-class storage vault built on top of Telegram `Saved Messages`.

## Local Workspace

Current laptop workspace:
- Project root: `C:\Users\harsh\OneDrive\Documents\open source apps\zenogram`
- Flutter SDK: `C:\Users\harsh\.puro\envs\stable\flutter`
- Android SDK: `C:\Users\harsh\AppData\Local\Android\Sdk`

If the project is moved again, update `android/local.properties` instead of hardcoding a different path in source files.

## Planning Docs

The current source of truth is:
- [ZENOGRAM_BUILD_CONTRACT.md](./docs/ZENOGRAM_BUILD_CONTRACT.md)
- [ZENOGRAM_FEATURE_MATRIX.md](./docs/ZENOGRAM_FEATURE_MATRIX.md)
- [IMPLEMENTATION_BACKLOG.md](./docs/IMPLEMENTATION_BACKLOG.md)
- [UI_RESET_BACKLOG.md](./docs/UI_RESET_BACKLOG.md)
- [zenogram_ui_visualization.html](./docs/zenogram_ui_visualization.html)

These documents define:
- Telegram feature parity expectations
- Zenogram storage-vault scope
- Zenogram Preferences structure
- architecture and module boundaries
- performance and low-end device requirements
- phase-by-phase verification gates
- the Android-first UI reset gate

## Current Execution Order

The product goal remains multiplatform, but the current execution order is:
- Android UI and auth reset first
- Telegram-faithful Android visual baseline first
- login UX reliability first
- later feature slices only after the Android auth, chats, settings, search, and storage surfaces are credible

## Project Status

The repository currently contains implemented feature slices plus an active Android UI reset. Future implementation must follow the planning documents above so that no UI surface ships as a dummy shell and no later slice proceeds on top of rejected Android UX.
