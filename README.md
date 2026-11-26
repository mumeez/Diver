# Diver

A Nautilus-inspired file manager for macOS, built with native SwiftUI and AppKit. Diver is an early alpha for macOS 26+.

![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)
![macOS](https://img.shields.io/badge/macOS-26%2B-blue.svg)
![Status](https://img.shields.io/badge/Status-Alpha%200.1.0-orange.svg)

## Overview

Diver is a two-pane file browser with Quick Look, file operations, and a token-based theme engine. It is distributed as a Swift Package that builds a runnable `.app` bundle without Xcode.

> **Warning:** Diver is early-stage, unsandboxed software. It reads, moves, copies, and deletes files with your user privileges. Test it with disposable folders first (see [Safe testing](#safe-testing)).

## Status

Alpha 0.1.0:

- `Scripts/test.sh` passes 18 Swift Testing tests.
- `Scripts/build-app.sh` builds `dist/Diver.app`.
- A smoke launch of the built app succeeds.

Implemented so far:

- SwiftUI app shell with sidebar, toolbar, breadcrumbs, grid/list views, status bar
- Two-pane split view with cross-pane drag (move by default, Cmd to copy)
- Native Quick Look, file operations (copy/move/trash/new folder), hidden-file toggle, sorting, filtering
- Token-based theme engine with six bundled palettes and a theme switcher
- Scuba-diver-head app icon with the white margin removed and a transparent background; see [ASSETS.md](ASSETS.md) for provenance and licensing
- App-level Navigate, View, and File menus with shortcuts for back/forward/up/home/location/filter, Cmd+1/2, Cmd+Shift+., Cmd+R, Cmd+Option+S, Cmd+Option+Left/Right, Cmd+Shift+N, duplicate, trash, Quick Look, select all, copy/cut/paste, and standard Cmd+W
- Rename via F2/Return: Return is handled in the file pane; SwiftUI cannot bind F2, so the menu uses Cmd+Option+R

Notable fixes:

- Hidden-files toggle mirrors state on `WorkspaceController`, applies to both panes, and refreshes immediately.
- `BrowserSession` forwards `DirectoryStore` changes, so folder/filter/hidden updates render on first click.
- Catppuccin `accent`/`borderActive`/`focusRing` are teal `#08b9a1` with secondary green `#a6d189`; Dracula uses green `#50fa7b` for all three.

Still unimplemented: real tabs, new window, reopen, undo/redo, global search, AppKit-backed views, horizontal split, and system themes persistence. File I/O is currently synchronous on the main actor.

## Requirements

- macOS 26 or later
- Apple Command Line Tools with the macOS 26.5 SDK installed at `/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk`
- Swift 6.2 toolchain (included with the Command Line Tools)

Xcode is not required. The scripts pin `SDKROOT` to the macOS 26.5 SDK because the macOS 27 SDK reimplements SwiftUI `@State` as a macro whose plugin ships only with Xcode.

## Build and run

Clone the repository, then run the following from its root:

```sh
# Tests (Swift Testing)
Scripts/test.sh

# Runnable release app bundle
Scripts/build-app.sh
open dist/Diver.app
```

Both scripts pin the SDK automatically. For direct `swift` commands, export it yourself:

```sh
export SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk

swift build          # debug executable
swift run Diver      # launch from source
```

Use `Scripts/test.sh` rather than raw `swift test`: it explicitly loads the CLT `TestingMacros` plugin, which the plain command does not. If you switch SDK versions, run `rm -rf .build` once before rebuilding.

## Usage

Launch `dist/Diver.app`. Press Cmd+L to enter a location, Cmd+1/Cmd+2 to switch between grid and list views, and drag files between panes to move them (hold Cmd to copy). Rename with Return or F2; the File menu also offers Cmd+Option+R because SwiftUI cannot bind F2.

### Safe testing

Use a disposable folder first because Diver is still early-stage and unsandboxed:

```sh
mkdir -p ~/Diver-Test
touch ~/Diver-Test/{a.txt,b.txt,c.md}
open dist/Diver.app
```

In Diver, press Cmd+L and paste `~/Diver-Test`. Test navigation, selection, rename, duplicate, split view, drag between panes, Quick Look, copy/cut/paste, and Trash there. Avoid important folders (Documents, Desktop, iCloud Drive, or synced work folders) until you trust the build.

## Configuration

- `SDKROOT` — overrides the SDK used by `swift build` and `swift test`. The scripts set it to the installed macOS 26.5 SDK when unset.
- `Sources/DiverCore/Themes/*.json` — six bundled palettes. Edit or add a JSON file to change the available themes; views read semantic tokens through `\.diverTheme`.
- `Info.plist` — bundle metadata, minimum system version (26.0), icon name, and a folder document type for future default-handler registration.

Regenerate the app icon with:

```sh
Scripts/make-icon.sh                       # uses Resources/AppIcon-source.png
Scripts/make-icon.sh path/to/other-image   # accepts another image, including WebP
```

`Scripts/prepare-icon.swift` crops the white margin and makes the background transparent before `sips` and `iconutil` generate the icon sizes. The script writes `Resources/AppIcon.icns` and a 256px `Resources/AppIcon-preview.png`; `Scripts/build-app.sh` copies the `.icns` into the bundle. See [ASSETS.md](ASSETS.md) for artwork provenance and licensing.

## Layout

| Path | Purpose |
|---|---|
| `Sources/DiverCore/` | Models, theme engine, directory/session stores, file operations, places |
| `Sources/DiverCore/Themes/` | Six bundled theme JSON files (canonical palette values) |
| `Sources/Diver/` | SwiftUI app and views |
| `Sources/Diver/WorkspaceController.swift` | Coordinates panes and window-level state |
| `Sources/Diver/DiverCommands.swift` | App-level menus and keyboard shortcuts |
| `Tests/DiverTests/` | Swift Testing suites for themes, palettes, and file operations |
| `Tests/DiverTests/FileOperationsTests.swift` | Rename, duplicate, and collision-safety tests |
| `Resources/AppIcon.icns` | App icon bundle copied into `dist/Diver.app` |
| `Resources/AppIcon-source.png` | User-provided scuba-diver-head artwork used as the icon source; see [ASSETS.md](ASSETS.md) |
| `Resources/AppIcon-preview.png` | 256px preview of the current icon |
| `Info.plist` | Bundle metadata, app icon, minimum macOS version, and folder document type |
| `Package.swift` | Swift package manifest (Swift 6.2, macOS 26+) |
| `Scripts/build-app.sh` | Assembles `dist/Diver.app` |
| `Scripts/test.sh` | Runs Swift Testing with the CLT `TestingMacros` plugin |
| `Scripts/make-icon.swift` | Legacy generated-mascot icon source; not used by `make-icon.sh` |
| `Scripts/prepare-icon.swift` | Crops the white margin and makes the icon background transparent |
| `Scripts/make-icon.sh` | Prepares the artwork and converts it into `AppIcon.icns` using `sips` and `iconutil` |
| `ASSETS.md` | Provenance and licensing notes for the app icon artwork |
| `LICENSE` | MIT license for the source code |

## Architecture notes

- Views consume semantic theme tokens through `\.diverTheme`; no hardcoded UI colors.
- `DirectoryStore` and `BrowserSession` are `@MainActor` `ObservableObject`s; directory enumeration runs off the main actor, and a load generation guard prevents stale results from overwriting newer ones.
- `FileOperations` never silently overwrites: rename and duplicate are collision-safe (` copy`, ` copy 2`, …) and reject invalid names.
- Views observe toasts through the `FileOperations` environment object.
- File views currently use SwiftUI `LazyVGrid` / `List`. A future performance target is AppKit-backed `NSCollectionView` / `NSTableView`; swap in via `NSViewRepresentable` when profiling demands it.
- Split view panes are independent `BrowserSession`s. Cross-pane drag uses SwiftUI `Transferable` URLs; Cmd-drag copies, plain drag moves.
- One-click navigation works because `BrowserSession` forwards `DirectoryStore` observation to its own observers; folder/filter/hidden changes render without a second click.
- Hidden-files state is global: `WorkspaceController` mirrors the toggle and applies it to both panes.
- Default folder-handler registration (`duti`) is not implemented yet.

## Troubleshooting

- **`swift test` cannot find `TestingMacros`** — use `Scripts/test.sh`, which loads the CLT plugin explicitly.
- **Build errors after changing SDKs** — run `rm -rf .build` once, then rebuild.
- **Scripts report "permission denied"** — run `chmod +x Scripts/*.sh`.
- **The app does not launch** — confirm you opened `dist/Diver.app` built by `Scripts/build-app.sh`, and that you are running macOS 26 or later.

## Contributing

Issues and pull requests are welcome. Before opening a PR, run `Scripts/test.sh` and `Scripts/build-app.sh`. See [ASSETS.md](ASSETS.md) before modifying or redistributing the icon artwork.

## License

The project source code is licensed under the MIT License; see [LICENSE](LICENSE). The MIT license does not cover the app icon artwork. Its provenance and reuse terms are documented in [ASSETS.md](ASSETS.md).
