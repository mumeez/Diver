# Project: Diver (macOS File Manager)

## Vision & Aesthetic
- **Goal:** A fast, native macOS file manager inspired by GNOME Nautilus's clean simplicity, combined with Hyprland / Niri / TUIOS / Rex-style window management and Ghostty's native macOS craft.
- **UI Priority:** Clean, modern, and sharp—avoid bloated legacy Finder-replacement looks.
- **Brand / Icon Vibe:** Deep-sea diving theme with dark slate/abyssal tones and a glowing neon green accent (like the Eldritch theme).

## Tech Stack & Build
- **Language / Frameworks:** Native Swift 5.9+, SwiftUI + AppKit (`@Observable`, macOS 14+).
- **Build & Run:** `swift run` from the project root (`~/Projects/Diver`).
- **Files:**
  - `Package.swift`
  - `Sources/Diver/Themes.swift` (Color themes + file icon styles)
  - `Sources/Diver/FileSystem.swift` (Directory loading, SF Symbol mapping, drag/drop file ops)
  - `Sources/Diver/TilingEngine.swift` (BSP tiling tree, Scroll/Float state, `DiverStore`)
  - `Sources/Diver/DiverApp.swift` (Toolbar, Nautilus sidebar, breadcrumbs, workspace modes)

## Core Features Implemented (v0.1)
- **Window Management (`+ Space` split button with mode dropdown):**
  - **Tile:** Hyprland dwindle-style BSP auto-tiling along the active pane's longest axis, with draggable dividers.
  - **Scroll:** Niri-style horizontal strip that auto-scrolls to the focused space.
  - **Float:** Free-floating draggable/resizable spaces with click-to-front z-ordering.
- **Themes (Toolbar Dropdown):** Eldritch (default), Catppuccin Mocha, Dracula, Rosé Pine, Tokyo Night.
- **File Icons:** Switchable styles (Theme Tinted, Neon Outline, Minimal Mono, macOS Native) + size slider.
- **Keybinds (App-scoped `Cmd` combos to avoid WM/terminal conflicts):**
  - `Cmd + \` : Add Space
  - `Cmd + Shift + M` : Cycle Tile / Scroll / Float
  - `Cmd + W` : Close active space
  - `Cmd + Shift + [` / `]` : Cycle focused space
  - `Cmd + [` / `]` : Back / Forward
  - `Cmd + L` : Edit path bar
  - `Cmd + B` : Toggle sidebar
  - `Cmd + Shift + .` : Toggle hidden files

## Planned Next Steps
- Ghostty-style config file (`~/.config/diver/config`) for persistent settings and custom keybinds.
- Native QuickLook (`Space` to preview) and image/PDF thumbnails via `QLThumbnailGenerator`.
- Context menus (New Folder, Rename, Move to Trash, Open in Terminal).
- App bundling (`.app` with custom `.icns` Diver icon).
