<p align="center">
  <img src="Assets/DiverIcon-MaskDark.png" width="140" alt="Diver App Icon" />
</p>

<h1 align="center">Diver</h1>

<p align="center">
  <strong>A fast, native macOS file manager with Hyprland Dwindle / Niri Scroll / Float tiling, inline media preview, and Ghostty-style craft.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/status-v0.2.1--alpha-37F499?style=flat-square&labelColor=171928" alt="Alpha Status" />
  <img src="https://img.shields.io/badge/platform-macOS%2014%2B-04D1F9?style=flat-square&labelColor=171928" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/swift-5.9%2B-orange?style=flat-square&labelColor=171928" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/built%20with-Gemini%20Neon-A855F7?style=flat-square&labelColor=171928" alt="Built with Gemini Neon" />
  <img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square&labelColor=171928" alt="MIT License" />
</p>

---

## Screenshots

<p align="center">
  <img src="Assets/Screenshots/diver-dwindle-eldritch.png" alt="Diver in Dwindle tiling mode with the Eldritch theme" width="100%" />
  <br />
  <em>Dwindle BSP auto-tiling with the Eldritch theme</em>
</p>

<p align="center">
  <img src="Assets/Screenshots/diver-float-rose-pine.png" alt="Diver in Float mode with the Rosé Pine theme" width="100%" />
  <br />
  <em>Float mode with overlapping spaces and the Rosé Pine theme</em>
</p>

---

## Why Diver?

macOS Finder hasn't meaningfully evolved in years, and most third-party replacements feel like bloated legacy clones. Meanwhile, modern desktop tools — **GNOME Nautilus**, **Hyprland**, **Niri**, **TUIOS**, **Ghostty**, and **Rex** — proved that daily tools can be fast, keyboard-first, beautifully themed, and genuinely fun to use.

**Diver** brings that philosophy to macOS as a **100% native Swift / SwiftUI + AppKit** file manager:

- **Zero Electron, zero web views** — instant startup and native macOS performance.
- **Built-in workspace tiling** — split folders in a true **Hyprland Dwindle** spiral, slide through a **Niri-style Scroll** strip, or arrange **Floating** panes.
- **Crafted to match your setup** — 17 built-in dark & light themes, 6 text-free app icons that sync across your Dock and `/Applications`, translucent window opacity, and a clean `~/.config/diver/config` file you can hot-reload live.

> **Note:** Diver is currently in **Alpha (`v0.2.1-alpha`)**. Core navigation, tiling, media preview, and file operations work great for daily testing, and feedback or feature requests are always welcome!

---

## Features

### Window & Space Management
- **Dwindle Mode:** True Hyprland-style spiral BSP auto-tiling (`H → V → H → V`) with draggable split handles and `⌘J` split-direction toggling.
- **Scroll Mode:** Niri-style horizontal strip that auto-scrolls to your focused space, with `⌘-` / `⌘=` column width controls.
- **Float Mode:** Free-floating draggable and resizable spaces with click-to-front z-ordering.
- **Zoom Active Space (`⌘⇧↩`):** Temporarily maximize any tiled space to 100%, then restore your exact split tree.
- **Configurable Startup Spaces:** Open 1, 2, 3, or 4 spaces automatically on launch.

### Preview, Thumbnails & QuickLook
- **Inline Preview Inspector (`⌘⇧P`):**
  - **Images:** Full-aspect preview with pixel dimensions and metadata.
  - **Video Playback:** Highlight any `.mp4`, `.mov`, `.m4v`, `.mkv`, `.avi`, or `.webm` to play, pause, and scrub right inside the preview pane via native `AVKit`.
  - **PDFs & Code/Text:** First-page PDF preview with page count, plus monospaced code/config snippets.
- **Real Grid Thumbnails:** Async `QLThumbnailGenerator` thumbnails for images, videos, and PDFs.
- **Native QuickLook (`Space`):** Instant macOS QuickLook modal synced to your selection.

### Daily-Driver File Operations
- **Context Menus & Shortcuts:** New Folder (`⌘⇧N`), Inline Rename, Duplicate (`⌘D`), Copy / Cut / Paste (`⌘C` / `⌘X` / `⌘V`) across spaces, Move to Trash (`⌘⌫`), Copy Path, Pin Folder to Sidebar, Reveal in Finder, and Open in Terminal (`⌘⇧T` — supports Ghostty, Rex, Kitty, WezTerm, iTerm, Terminal).
- **Hidden Files Toggle:** `⌘⇧.` or the toolbar eye button (persisted to config).
- **Multi-Select & Keyboard Navigation:** `Click`, `⌘+Click`, `⇧+Click`, `⌘A`, Arrow keys, `Return` to open, `Backspace` / `⌘↑` to parent folder.
- **Live Directory Watching:** Automatically refreshes panes when external apps create, rename, or delete files.
- **Command Palette & Fuzzy Jump (`⌘K`):** Jump to subfolders, recent/pinned directories, switch themes, or run any action from one fast overlay.

### Themes, Icons & Ghostty-Style Config
- **17 Built-In Themes:**
  - *Dark (12):* Eldritch, Abyssal Diver, Catppuccin Mocha, Dracula, Rosé Pine, Tokyo Night, Kanagawa Wave, Gruvbox Dark, Nord, Everforest Dark, Oxocarbon, Vesper.
  - *Light (5):* Catppuccin Latte, Rosé Pine Dawn, Tokyo Night Day, Gruvbox Light, Abyssal Daylight.
- **6 Text-Free App Icons** (switchable live in **Settings → App Icon**, synced to both the Dock and `/Applications/Diver.app`):
  - Swan Dive · Ocean, Swan Dive · Eldritch, Scuba Helmet · Coral, Scuba Helmet · Abyssal, Diver Mask · Dark, Diver Mask · Light.
- **Ghostty-Style Config (`~/.config/diver/config`):** Human-readable `key = value` config with live hot-reload (`⌘⇧,`) and a full GUI **Settings** panel (`⌘,`).

---

## Installing & Running the Alpha

### Option 1: Download Prebuilt `Diver.app` (Apple Silicon · No Xcode Needed)
1. Grab **`Diver-v0.2.1-alpha-macOS-arm64.zip`** from the [**Latest Alpha Release**](https://github.com/mumeez/Diver/releases/tag/v0.2.1-alpha).
2. Unzip and drag **`Diver.app`** into `/Applications`.
3. Since this alpha build is ad-hoc signed (not yet Apple-notarized), clear the quarantine attribute once before opening:
   ```bash
   xattr -cr /Applications/Diver.app
   ```
4. Launch **Diver** from Spotlight, Raycast, or `/Applications`.

### Option 2: Build & Run from Source

**Requirements:** macOS 14.0 (Sonoma) or newer, and Xcode or Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/mumeez/Diver.git
cd Diver
swift run
```

> **macOS 27 / Command Line Tools Note:** If you are building with standalone Command Line Tools (without full Xcode) and see a `SwiftUIMacros` error on `MacOSX27.sdk`, point `SDKROOT` to the bundled `MacOSX26.5.sdk`:
> ```bash
> SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift run
> ```

### Build Standalone `Diver.app` Yourself
```bash
./Scripts/build-app.sh
```
This builds a release binary, bundles `dist/Diver.app` with all icons, and outputs a distributable zip in `dist/`.

---

## Keybinds

| Shortcut | Action |
|---|---|
| `⌘K` | Command Palette & Fuzzy Jump |
| `⌘,` | Open Settings |
| `⌘⇧,` | Hot-Reload `~/.config/diver/config` |
| `⌘\` | Add Space |
| `⌘J` | Toggle Split Direction (Dwindle) |
| `⌘⇧↩` | Zoom / Unzoom Active Space |
| `⌘⇧M` | Cycle Dwindle / Scroll / Float |
| `⌘-` / `⌘=` | Narrow / Widen Column (Scroll Mode) |
| `⌘W` | Close Active Space |
| `⌘⇧[` / `⌘⇧]` | Previous / Next Space |
| `⌘[` / `⌘]` | Back / Forward |
| `⌘↑` or `⌫` | Enclosing Folder |
| `⌘L` | Edit Path Bar |
| `⌘B` | Toggle Places Sidebar |
| `⌘⇧P` | Toggle Preview Inspector |
| `⌘⇧.` | Toggle Hidden Files (Dotfiles) |
| `Space` | Native QuickLook Preview |
| `⌘⇧N` | New Folder |
| `⌘⇧T` | Open in Preferred Terminal |

---

## Configuration (`~/.config/diver/config`)

Diver automatically generates `~/.config/diver/config` on first launch. Edit it in your favorite editor and press **`⌘⇧,`** to reload live:

```ini
theme = eldritch
app-icon = mask-dark
icon-style = tinted
icon-size = 52
window-opacity = 1.00
layout-mode = dwindle
default-view-mode = grid
startup-spaces = 1
startup-path = ~
show-sidebar = true
show-hidden = false
show-preview = true
show-thumbnails = true
sort-by = name
sort-ascending = true
terminal = Ghostty
```

---

## Requesting Features & Reporting Bugs

Since Diver is in **Alpha**, your feedback directly shapes what gets built next:
- **Found a bug?** Open a [**Bug Report**](https://github.com/mumeez/Diver/issues/new?template=bug_report.yml).
- **Want a feature or theme?** Open a [**Feature Request**](https://github.com/mumeez/Diver/issues/new?template=feature_request.yml).
- **Track progress:** Check the [**Issues**](https://github.com/mumeez/Diver/issues) tab to see what's planned and upvote ideas with a 👍.

---

## Roadmap

- [ ] Apple-notarized `.app` bundle & Homebrew Cask (`brew install --cask diver`)
- [ ] Named Workspaces / Tabs (`1`–`9`) with independent Dwindle trees
- [ ] Session save & restore (`restore-session = true`)
- [ ] CLI launcher (`diver .` / `diver ~/Downloads`)
- [ ] Custom keybind remapping in `~/.config/diver/config`
- [ ] Git status badges & undo/redo for file operations

---

## Built with Gemini Neon

Diver is designed, directed, and tested by [@mumeez](https://github.com/mumeez), with the application code and icon generator built collaboratively using **Gemini Neon**.

Also check out its sibling app: [**Seeker**](https://github.com/mumeez/Seeker) — a calm, e-ink-inspired native macOS Markdown editor & EPUB e-reader.

---

## License

MIT © [mumeez](https://github.com/mumeez)
