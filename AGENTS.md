# Project: Diver (macOS File Manager)

## Vision & Aesthetic
- **Goal:** A fast, native macOS file manager inspired by GNOME Nautilus's clean simplicity, combined with Hyprland / Niri / TUIOS / Rex-style window management and native macOS craft.
- **UI Priority:** Clean, modern, and sharp—no Electron or web views.
- **Brand / Icon Vibe:** Deep-sea diving theme with dark slate/abyssal tones and a glowing neon green accent (Eldritch default).

## Tech Stack & Build
- **Language / Frameworks:** Native Swift 5.9+, SwiftUI + AppKit (`@Observable`, macOS 14+).
- **Build & Test:** `swift run` / `swift test` from `~/Projects/Diver` on macOS (or `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift run` on standalone macOS 27 Command Line Tools if `SwiftUIMacros` fails). GitHub Actions (`.github/workflows/ci.yml`) runs `swift build` and `swift test` on `macos-latest` on every push to `main` and PR.
- **Bundle `.app`:** `./Scripts/build-app.sh` (builds release binary, bundles `dist/Diver.app` with icons, and outputs a distributable zip in `dist/`).
- **Files (`Sources/Diver/`):**
  - `DiverApp.swift` — App entry point, toolbar, Places sidebar, breadcrumbs, workspace modes, keyboard shortcuts
  - `TilingEngine.swift` — Hyprland Dwindle BSP tiling tree, Niri Scroll strip, `DiverStore`
  - `SavedWorkspace.swift` — Named local layouts (`Workspaces → Save Workspace`)
  - `FileSystem.swift` — Directory loading, live watching, SF Symbol mapping, drag/drop & clipboard file ops
  - `FileOperations.swift` — Async off-main-thread file engine, conflict resolution, 50-step Undo/Redo
  - `PreviewPane.swift` — Inline preview inspector (images, AVKit video playback, PDFs, code/text) + `QLThumbnailGenerator` & QuickLook
  - `CommandPalette.swift` — Fuzzy jump & action palette (`⌘K`)
  - `Config.swift` — Plain-text config (`~/.config/diver/config`) with live hot-reload (`⌘⇧,`)
  - `Themes.swift` — 8 built-in dark & light themes + 4 file icon styles + 5 text-free app icons
  - `SettingsView.swift` — GUI Settings panel (`⌘,`), startup spaces, opacity, and live Dock icon switcher
  - `WelcomeAnnouncementView.swift` — Manual "What's New in Diver…" sheet

## Implemented Features (v0.2.2-beta + main)
- **Window & Space Management:** Dwindle BSP auto-tiling (`⌘J` split toggle, draggable dividers), Niri-style Scroll strip (`⌘-` / `⌘=`), Zoom Active Space (`⌘⇧↩`), configurable startup spaces (1–4), and named local saved workspaces. Float mode was removed; legacy `layout-mode = float` falls back to `dwindle`.
- **Preview & Thumbnails:** Inline media/PDF/code preview (`⌘⇧P`), async `QLThumbnailGenerator` grid thumbnails, and native QuickLook (`Space`).
- **Daily-Driver File Ops:** Context menus, New Folder (`⌘⇧N`), inline rename (`F2`, optional `Return`), Duplicate (`⌘D`), Filter (`⌘F`), Copy/Cut/Paste across spaces, Move (`⌘⌥V`), Move to Trash (`⌘⌫`), Pin to Sidebar, Open in Terminal (`⌘⇧T`), multi-select, live directory watching, `diver` CLI launcher, and Command Palette (`⌘K`).
- **Theming & Config:** 8 built-in themes (5 dark including `eink-night`, 3 light), 5 text-free app icons (including `lookout-scuba`), translucent window opacity, and `~/.config/diver/config`.

## Planned Next Steps
- Session save & restore (`restore-session = true`) and custom keybind overrides via `~/.config/diver/config`.
- Git status badges in folder views.
- Apple Developer signing & notarization + Homebrew Cask (`brew install --cask diver`).
