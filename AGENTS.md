# Project: Diver (macOS File Manager)

## Vision & Aesthetic
- **Goal:** A fast, native macOS file manager inspired by GNOME Nautilus's clean simplicity, combined with Hyprland / Niri / TUIOS / Rex-style window management and Ghostty's native macOS craft.
- **UI Priority:** Clean, modern, and sharp—zero Electron, zero web views, avoiding bloated legacy Finder-replacement looks.
- **Brand / Icon Vibe:** Deep-sea diving theme with dark slate/abyssal tones and a glowing neon green accent (Eldritch default).

## Tech Stack & Build
- **Language / Frameworks:** Native Swift 5.9+, SwiftUI + AppKit (`@Observable`, macOS 14+).
- **Build & Test:** `swift run` / `swift test` from `~/Projects/Diver` on macOS (or `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift run` on standalone macOS 27 Command Line Tools if `SwiftUIMacros` fails). GitHub Actions (`.github/workflows/ci.yml`) runs `swift build` and `swift test` on `macos-latest` on every push to `main` and PR.
- **Bundle `.app`:** `./Scripts/build-app.sh` (builds release binary, bundles `dist/Diver.app` with icons, and outputs a distributable zip in `dist/`).
- **Files (`Sources/Diver/`):**
  - `DiverApp.swift` — App entry point, toolbar, Nautilus sidebar, breadcrumbs, workspace modes, keyboard shortcuts
  - `TilingEngine.swift` — Hyprland Dwindle BSP tiling tree, Niri Scroll strip, Float state, `DiverStore`
  - `FileSystem.swift` — Directory loading, live watching, SF Symbol mapping, drag/drop & clipboard file ops
  - `PreviewPane.swift` — Inline preview inspector (images, AVKit video playback, PDFs, code/text) + `QLThumbnailGenerator` & QuickLook
  - `CommandPalette.swift` — Fuzzy jump & action palette (`⌘K`)
  - `Config.swift` — Ghostty-style config (`~/.config/diver/config`) with live hot-reload (`⌘⇧,`)
  - `Themes.swift` — 17 built-in dark & light themes + file icon styles
  - `SettingsView.swift` — GUI Settings panel (`⌘,`), startup spaces, opacity, and live Dock + `/Applications` icon switcher (6 text-free icons)

## Implemented Features (v0.2.2-beta)
- **Window & Space Management:** Dwindle BSP auto-tiling (`⌘J` split toggle, draggable dividers), Niri-style Scroll strip (`⌘-` / `⌘=`), Float mode, Zoom Active Space (`⌘⇧↩`), and configurable startup spaces (1–4).
- **Preview & Thumbnails:** Inline media/PDF/code preview (`⌘⇧P`), async `QLThumbnailGenerator` grid thumbnails, and native QuickLook (`Space`).
- **Daily-Driver File Ops:** Context menus, New Folder (`⌘⇧N`), inline rename, Duplicate (`⌘D`), Copy/Cut/Paste across spaces, Move to Trash (`⌘⌫`), Pin to Sidebar, Open in Terminal (`⌘⇧T`), multi-select, live directory watching, and Command Palette (`⌘K`).
- **Theming & Config:** 17 built-in themes (12 dark, 5 light), 6 text-free app icons, translucent window opacity, and `~/.config/diver/config`.

## Planned Next Steps
- Expand Swift Testing coverage (`Tests/DiverTests/`) for `TilingEngine` split/zoom behavior and `Config` parsing.
- Named Workspaces / Tabs (`1`–`9`), session save & restore, and custom keybind overrides via `~/.config/diver/config`.
- Apple Developer signing & notarization + Homebrew Cask (`brew install --cask diver`).
