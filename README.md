<p align="center">
  <img src="Assets/DiverIcon-Lookout.png" width="140" alt="Diver App Icon" />
</p>

<h1 align="center">Diver</h1>

<p align="center">
  <strong>A fast, native macOS file manager with Hyprland Dwindle &amp; Niri Scroll tiling, inline media preview, and plain-text config.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/status-v0.2.2--beta-37F499?style=flat-square&labelColor=171928" alt="Beta Status" />
  <img src="https://img.shields.io/badge/platform-macOS%2014%2B-04D1F9?style=flat-square&labelColor=171928" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/swift-5.9%2B-orange?style=flat-square&labelColor=171928" alt="Swift 5.9+" />
  <img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square&labelColor=171928" alt="MIT License" />
</p>

---

## Screenshots

<p align="center">
  <img src="Assets/Screenshots/diver-dwindle-eldritch.png" alt="Diver in Dwindle tiling mode with the Eldritch theme" width="100%" />
  <br />
  <em>Dwindle BSP auto-tiling with the Eldritch theme</em>
</p>

---

## Why I built Diver

I use tiling window managers on Linux. On my Mac I wanted the same sense of place when moving files between folders. Diver keeps both ends of a move visible, with a split layout for comparing folders and a scrolling layout for following a longer path.

[Project notes by mumeez](https://mumeez.org/diver) · [All projects](https://mumeez.org/)

## Features

### Window & Space Management
- **Dwindle Mode:** True Hyprland-style spiral BSP auto-tiling (`H → V → H → V`) with draggable split handles and `⌘J` split-direction toggling.
- **Scroll Mode:** Niri-style horizontal strip that auto-scrolls to your focused space, with `⌘-` / `⌘=` column width controls.
- **Zoom Active Space (`⌘⇧↩`):** Temporarily maximize any tiled space to 100%, then restore your exact split tree.
- **Configurable Startup Spaces:** Open 1, 2, 3, or 4 spaces automatically on launch.

### Preview, Thumbnails & QuickLook
- **Inline Preview Inspector (`⌘⇧P`):**
  - **Images:** Full-aspect preview with pixel dimensions and metadata.
  - **Video Playback:** Play, pause, and scrub `.mp4`, `.mov`, and `.m4v` natively inside the preview pane via `AVKit` (other container extensions such as `.mkv`, `.avi`, and `.webm` depend on installed macOS media codecs).
  - **PDFs & Code/Text:** First-page PDF preview with page count, plus monospaced code/config snippets.
- **Real Grid Thumbnails:** Async `QLThumbnailGenerator` thumbnails for images, videos, and PDFs.
- **Native QuickLook (`Space`):** Instant macOS QuickLook modal synced to your selection.

### Daily-Driver File Operations
- **Async File Engine, Progress HUD & Conflict Dialog:** Copy, move, duplicate, and trash run off the main thread with a cancellable progress HUD and a Replace / Keep Both / Skip conflict prompt (with Apply to All).
- **Undo / Redo (`⌘Z` / `⌘⇧Z`):** Full undo/redo stack for move, rename, and trash operations.
- **Multi-Select & Multi-File Drag/Drop:** Rubber-band marquee drag selection in both Grid and List views, anchored `⇧+Click` range selection, `⌘+Click` toggling, `⇧+Arrows`, multi-file drag & drop across panes/folders/sidebar/breadcrumbs, and full multi-file Cut (`⌘X`), Copy (`⌘C`), Paste (`⌘V`), Finder-style Move (`⌘⌥V`), Duplicate (`⌘D`), and Trash (`⌘⌫`).
- **Context Menus & Shortcuts:** New Folder (`⌘⇧N`), Inline Rename (`F2`, plus optional Finder-style `Return` to rename), Copy Path, Pin Folder to Sidebar, Reveal in Finder, and Open in Terminal (`⌘⇧T` — supports Ghostty, Rex, Kitty, WezTerm, iTerm, Terminal).
- **Hidden Files Toggle:** `⌘⇧.` or the toolbar eye button (persisted to config).
- **Live Directory Watching & CLI Launcher:** Automatically refreshes panes on external changes, and includes a `diver` CLI launcher (`diver .` or `diver ~/Downloads`).
- **Command Palette & Fuzzy Jump (`⌘K`):** Jump to subfolders, recent/pinned directories, switch themes, or run any action from one fast overlay.

### Themes, Icons & Plain-Text Config
- **8 Curated Themes:**
  - *Dark (5):* Abyssal Diver (default), Eldritch, Catppuccin Mocha, Rosé Pine, E-Ink Night.
  - *Light (3):* Abyssal Daylight, Rosé Pine Dawn, Catppuccin Latte.
- **5 Text-Free App Icons** (switchable live in **Settings → App Icon**):
  - Diver Mask · Dark (default), Diver Mask · Light, Swan Dive · Eldritch, Scuba Helmet · Abyssal, Lookout · Scuba.
- **Plain-Text Config (`~/.config/diver/config`):** Human-readable `key = value` config with live hot-reload (`⌘⇧,`) and a full GUI **Settings** panel (`⌘,`).

---

## Installing & Running the Beta

### Option 1: Download Prebuilt `Diver.app` (Apple Silicon · No Xcode Needed)
1. Grab the latest Apple Silicon `.zip` from the [**Releases page**](https://github.com/mumeez/Diver/releases).
2. Unzip and drag **`Diver.app`** into `/Applications`.
3. Since this pre-notarization beta build is ad-hoc signed, clear the quarantine attribute once before opening:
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

### Install the `diver` CLI Launcher
After placing `Diver.app` in `/Applications`, symlink the bundled CLI script into your `PATH`:
```bash
ln -sf /Applications/Diver.app/Contents/Resources/diver /usr/local/bin/diver
diver .
diver ~/Downloads
```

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
| `⌘F` | Filter Current Space |
| `⌘,` | Open Settings |
| `⌘⇧,` | Hot-Reload `~/.config/diver/config` |
| `⌘\` | Add Space |
| `⌘J` | Toggle Split Direction (Dwindle) |
| `⌘⇧↩` | Zoom / Unzoom Active Space |
| `⌘⇧M` | Cycle Dwindle / Scroll |
| `⌘-` / `⌘=` | Narrow / Widen Column (Scroll Mode) |
| `⌘W` | Close Active Space (or Window on Last Space) |
| `⌘⇧[` / `⌘⇧]` | Previous / Next Space |
| `⌘⌥←/→/↑/↓` | Focus Pane Directionally |
| `⌘⌥⇧←/→/↑/↓` | Move / Swap Pane Directionally |
| `⌘[` / `⌘]` | Back / Forward |
| `⌘↑` or `⌫` | Enclosing Folder |
| `⌘L` | Edit Path Bar |
| `⌘B` | Toggle Places Sidebar |
| `⌘⇧P` | Toggle Preview Inspector |
| `⌘⇧.` | Toggle Hidden Files (Dotfiles) |
| `Space` | Native QuickLook Preview |
| `F2` | Rename Selected Item (optional `Return` via config) |
| `⌘O` / `⌘↓` | Open Selected Item |
| `⌘D` | Duplicate Selected Items |
| `⌘Z` / `⌘⇧Z` | Undo / Redo File Operation |
| `⌘C` / `⌘X` / `⌘V` | Copy / Cut / Paste |
| `⌘⌥V` | Move Copied Items Here (Finder Style) |
| `⌘⌫` | Move Selected Items to Trash |
| `⌘⇧N` | New Folder |
| `⌘⇧T` | Open in Preferred Terminal |

---

## Configuration (`~/.config/diver/config`)

Diver automatically generates `~/.config/diver/config` on first launch. Edit it in your favorite editor and press **`⌘⇧,`** to reload live:

```ini
theme = abyssal-diver
app-icon = mask-dark
icon-style = tinted
icon-size = 48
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
return-key-renames = false
terminal = Ghostty
```

---

## Project notes

This is a personal project. The source is here for anyone curious about the design. The working tree can differ from the latest downloadable beta.

### On `main` (since `v0.2.2-beta`)

Use **Workspaces → Save Workspace** to remember folders, splits, view modes and the focused pane. Reopen a layout by name. Replacing a file overwrites its contents permanently. Use **Keep Both** for anything you may need later.

## Roadmap

- [x] Named layouts from **Workspaces → Save Workspace** (local to this Mac)
- [ ] Session save & restore (`restore-session = true`)
- [x] CLI launcher (`diver .` / `diver ~/Downloads`)
- [x] Async file operations with conflict resolution & undo/redo (`⌘Z` / `⌘⇧Z`)
- [ ] Custom keybind remapping in `~/.config/diver/config`
- [ ] Git status badges

---

## License

MIT © [mumeez](https://github.com/mumeez)

<sub>Created by [@mumeez](https://github.com/mumeez) with collaborative engineering from Gemini Neon and ChatGPT. Also check out sibling app [Seeker](https://github.com/mumeez/Seeker).</sub>
