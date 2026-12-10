import Foundation
import Testing
@testable import Diver

@Suite("FileOps Safety & Validation")
struct FileOpsTests {
    @Test("Sanitize terminal app names blocks path traversal")
    func sanitizeAppName() {
        #expect(FileOps.sanitizeAppName("Ghostty") == "Ghostty")
        #expect(FileOps.sanitizeAppName("Ghostty.app") == "Ghostty")
        #expect(FileOps.sanitizeAppName("  Kitty  ") == "Kitty")
        #expect(FileOps.sanitizeAppName("../Evil") == nil)
        #expect(FileOps.sanitizeAppName("/System/Applications/Calculator") == nil)
        #expect(FileOps.sanitizeAppName("Foo\\Bar") == nil)
        #expect(FileOps.sanitizeAppName("   ") == nil)
        #expect(FileOps.sanitizeAppName("Bad\0Name") == nil)
    }

    @Test("File name validation rejects invalid and dangerous names")
    func validFileName() {
        #expect(FileOps.isValidFileName("notes.md"))
        #expect(FileOps.isValidFileName(".gitignore"))
        #expect(!FileOps.isValidFileName(""))
        #expect(!FileOps.isValidFileName("   "))
        #expect(!FileOps.isValidFileName("."))
        #expect(!FileOps.isValidFileName(".."))
        #expect(!FileOps.isValidFileName("a/b"))
        #expect(!FileOps.isValidFileName("a:b"))
        #expect(!FileOps.isValidFileName("a\0b"))
    }

    @Test("Destination-inside-source guard blocks self and descendants but allows siblings")
    func destinationInsideSource() {
        let src = URL(fileURLWithPath: "/tmp/diver-folder")
        let same = URL(fileURLWithPath: "/tmp/diver-folder")
        let child = URL(fileURLWithPath: "/tmp/diver-folder/nested/sub")
        let siblingWithPrefix = URL(fileURLWithPath: "/tmp/diver-folder-2")

        #expect(FileOps.isDestination(same, sameOrInside: src))
        #expect(FileOps.isDestination(child, sameOrInside: src))
        #expect(!FileOps.isDestination(siblingWithPrefix, sameOrInside: src))
    }

    @Test("Rename supports normal and case-only renames and rejects invalid names")
    func renameOperations() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("diver-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let file = tmp.appendingPathComponent("hello.txt")
        try "hi".write(to: file, atomically: true, encoding: .utf8)

        // Reject invalid name
        if case .success = FileOps.renameResult(url: file, to: "..") {
            Issue.record("Expected rename to '..' to fail")
        }

        // Case-only rename
        let upper = try FileOps.renameResult(url: file, to: "Hello.txt").get()
        #expect(upper.lastPathComponent == "Hello.txt")
        #expect(FileManager.default.fileExists(atPath: upper.path))

        // Normal rename
        let renamed = try FileOps.renameResult(url: upper, to: "world.txt").get()
        #expect(renamed.lastPathComponent == "world.txt")
        #expect(FileManager.default.fileExists(atPath: renamed.path))
    }

    @Test("Transfer refuses moving a directory into its own subfolder")
    func transferSelfNestingBlocked() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("diver-transfer-\(UUID().uuidString)")
        let parent = tmp.appendingPathComponent("parent")
        let child = parent.appendingPathComponent("child")
        try FileManager.default.createDirectory(at: child, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let result = FileOps.transferResult(urls: [parent], to: child, copy: false)
        #expect(result.succeeded.isEmpty)
        #expect(result.failures.count == 1)
    }
}

@Suite("Config Parsing & Sanitization")
struct ConfigTests {
    @Test("Config parses values and clamps out-of-range settings")
    func parseAndClamp() {
        let raw = """
        # Comment
        theme = dracula
        icon-size = 999
        window-opacity = 0.20
        startup-spaces = 99
        show-hidden = yes
        terminal = ../EvilApp
        pinned = ~/Projects
        """
        let cfg = DiverConfig.parse(raw)
        #expect(cfg.themeID == "dracula")
        #expect(cfg.iconSize == 84)
        #expect(cfg.windowOpacity == 0.78)
        #expect(cfg.startupSpaces == 4)
        #expect(cfg.showHiddenFiles == true)
        #expect(cfg.terminalApp == "Ghostty")
        #expect(cfg.pinnedPaths == ["~/Projects"])
    }

    @Test("Config serialization strips newline injection")
    func serializationSanitizesNewlines() {
        var cfg = DiverConfig()
        cfg.startupPath = "~/Projects\nterminal = Evil"
        cfg.pinnedPaths = ["~/Docs\nshow-hidden = true"]
        let output = cfg.serialized()
        #expect(!output.contains("\nterminal = Evil"))
        #expect(!output.contains("\nshow-hidden = true\n#"))
    }
}

@Suite("TilingEngine Tree Operations")
struct TilingEngineTests {
    @Test("Dwindle split, toggle axis, ratio clamping, and removal")
    func tileTreeBehavior() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let p1 = PaneState(url: home)
        let p2 = PaneState(url: home)
        defer {
            p1.stopWatching()
            p2.stopWatching()
        }

        let initial: TileNode = .leaf(p1)
        let split = initial.splitting(paneID: p1.id, axis: .horizontal, newPane: p2)
        #expect(split.allPanes.count == 2)
        #expect(split.parentSplitAxis(for: p1.id) == .horizontal)
        #expect(split.parentSplitAxis(for: p2.id) == .horizontal)

        let toggled = split.togglingParentSplitAxis(for: p2.id)
        #expect(toggled.parentSplitAxis(for: p1.id) == .vertical)

        if case .split(let splitID, _, _, _, _) = toggled {
            let clampedHigh = toggled.updatingRatio(splitID: splitID, newRatio: 5.0)
            if case .split(_, _, let r, _, _) = clampedHigh {
                #expect(r == 0.85)
            }
            let clampedLow = toggled.updatingRatio(splitID: splitID, newRatio: -1.0)
            if case .split(_, _, let r, _, _) = clampedLow {
                #expect(r == 0.15)
            }
        } else {
            Issue.record("Expected split node")
        }

        let afterRemove = toggled.removing(paneID: p2.id)
        #expect(afterRemove?.allPanes.map(\.id) == [p1.id])
    }

    @Test("Directional focus, pane swap, and Scroll column width clamping")
    func directionalFocusSwapAndScrollResize() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let p1 = PaneState(url: home)
        let p2 = PaneState(url: home)
        let p3 = PaneState(url: home)
        defer {
            p1.stopWatching()
            p2.stopWatching()
            p3.stopWatching()
        }

        // Dwindle tree: p1 on left, p2 (top-right) and p3 (bottom-right) stacked vertically
        let store = DiverStore()
        defer {
            for p in store.root.allPanes { p.stopWatching() }
        }
        store.layoutMode = .tile
        store.root = .split(
            id: UUID(),
            axis: .horizontal,
            ratio: 0.5,
            first: .leaf(p1),
            second: .split(id: UUID(), axis: .vertical, ratio: 0.5, first: .leaf(p2), second: .leaf(p3))
        )
        store.focusedPaneID = p1.id

        // Spatial focus: p1 -> right -> p2 or p3; p2 -> down -> p3 -> up -> p2 -> left -> p1
        store.focusedPaneID = p2.id
        store.focusPane(direction: .down)
        #expect(store.focusedPaneID == p3.id)
        store.focusPane(direction: .up)
        #expect(store.focusedPaneID == p2.id)
        store.focusPane(direction: .left)
        #expect(store.focusedPaneID == p1.id)
        store.focusPane(direction: .right)
        #expect(store.focusedPaneID == p2.id || store.focusedPaneID == p3.id)

        // Swap p2 with p3 vertically
        store.focusedPaneID = p2.id
        store.swapFocusedPane(direction: .down)
        let rectsAfterSwap = store.root.layoutRects(in: CGRect(x: 0, y: 0, width: 1000, height: 1000))
        #expect(rectsAfterSwap[p2.id]!.midY > rectsAfterSwap[p3.id]!.midY)

        // Scroll mode: left/right focus, swap, and column width clamping
        store.layoutMode = .scroll
        store.focusedPaneID = p1.id
        store.focusPane(direction: .right)
        #expect(store.focusedPaneID == p3.id)
        store.swapFocusedPane(direction: .left)
        #expect(store.root.allPanes.map(\.id) == [p3.id, p1.id, p2.id])

        store.setScrollWidth(for: p3.id, width: 100)
        #expect(p3.scrollWidth == 280)
        store.setScrollWidth(for: p3.id, width: 2000)
        #expect(p3.scrollWidth == 960)
        store.setScrollWidth(for: p3.id, width: 620)
        #expect(p3.scrollWidth == 620)
    }

    @Test("Float window move and edge/corner resize clamp cleanly to workspace bounds")
    func floatMoveAndResizeClamping() {
        let workspace = CGSize(width: 1000, height: 700)
        let start = CGRect(x: 100, y: 80, width: 400, height: 300)

        // Move clamping to workspace bounds
        let movedNeg = PaneState.movedFloatFrame(start: start, translation: CGSize(width: -500, height: -500), workspaceSize: workspace)
        #expect(movedNeg.origin == CGPoint(x: 0, y: 0))
        let movedFar = PaneState.movedFloatFrame(start: start, translation: CGSize(width: 2000, height: 2000), workspaceSize: workspace)
        #expect(movedFar.origin == CGPoint(x: 920, y: 660))

        // Left-edge resize preserves rightEdge and enforces minWidth (280)
        let leftShrunk = PaneState.resizedFloatFrame(start: start, edge: .left, translation: CGSize(width: 300, height: 0), workspaceSize: workspace)
        #expect(leftShrunk.maxX == start.maxX)
        #expect(leftShrunk.width == 280)

        // Bottom-right resize clamps to workspace edge
        let brExpanded = PaneState.resizedFloatFrame(start: start, edge: .bottomRight, translation: CGSize(width: 900, height: 900), workspaceSize: workspace)
        #expect(brExpanded.maxX == 1000)
        #expect(brExpanded.maxY == 700)

        // Bottom-left resize adjusts both x/width and height
        let bl = PaneState.resizedFloatFrame(start: start, edge: .bottomLeft, translation: CGSize(width: -50, height: 60), workspaceSize: workspace)
        #expect(bl.origin.x == 50)
        #expect(bl.width == 450)
        #expect(bl.height == 360)
    }
}

@Suite("Multi-Select, Marquee & Drag Batch")
struct MultiSelectTests {
    private func makeTestItems(in dir: URL, names: [String]) -> [FileItem] {
        names.map { name in
            FileItem(
                url: dir.appendingPathComponent(name),
                name: name,
                isDirectory: false,
                isHidden: false,
                size: 10,
                modifiedDate: .now
            )
        }
    }

    @Test("Shift-Click anchors from initial clicked item and Cmd-Click toggles cleanly")
    func shiftAndCommandSelection() {
        let dir = FileManager.default.temporaryDirectory
        let pane = PaneState(url: dir)
        defer { pane.stopWatching() }
        let items = makeTestItems(in: dir, names: ["a.txt", "b.txt", "c.txt", "d.txt", "e.txt"])
        pane.items = items

        // Click item 1 (b.txt) -> anchor = b.txt
        pane.select(item: items[1], modifiers: [])
        #expect(pane.selectedIDs == [items[1].url])
        #expect(pane.selectionAnchorURL == items[1].url)

        // Shift-click item 3 (d.txt) -> selects b, c, d; anchor stays at b
        pane.select(item: items[3], modifiers: [.shift])
        #expect(pane.selectedIDs == Set([items[1].url, items[2].url, items[3].url]))
        #expect(pane.selectionAnchorURL == items[1].url)

        // Shift-click item 0 (a.txt) -> selects a, b (anchored at b!)
        pane.select(item: items[0], modifiers: [.shift])
        #expect(pane.selectedIDs == Set([items[0].url, items[1].url]))
        #expect(pane.selectionAnchorURL == items[1].url)

        // Cmd-click item 4 (e.txt) -> adds e.txt
        pane.select(item: items[4], modifiers: [.command])
        #expect(pane.selectedIDs == Set([items[0].url, items[1].url, items[4].url]))

        // Cmd-click item 1 (b.txt) -> removes b.txt
        pane.select(item: items[1], modifiers: [.command])
        #expect(pane.selectedIDs == Set([items[0].url, items[4].url]))
    }

    @Test("Marquee selection intersects item frames and supports Shift-add and Cmd-toggle")
    func marqueeSelection() {
        let dir = FileManager.default.temporaryDirectory
        let pane = PaneState(url: dir)
        defer { pane.stopWatching() }
        let items = makeTestItems(in: dir, names: ["a.txt", "b.txt", "c.txt"])
        pane.items = items

        let frames: [URL: CGRect] = [
            items[0].url: CGRect(x: 10, y: 10, width: 80, height: 80),
            items[1].url: CGRect(x: 100, y: 10, width: 80, height: 80),
            items[2].url: CGRect(x: 190, y: 10, width: 80, height: 80)
        ]

        // Fresh marquee covering a and b
        let rectAB = CGRect(x: 0, y: 0, width: 140, height: 100)
        pane.applyMarqueeSelection(rect: rectAB, itemFrames: frames, baseSelection: [], additive: false, toggle: false)
        #expect(pane.selectedIDs == Set([items[0].url, items[1].url]))

        // Additive marquee covering c with baseSelection = {a}
        let rectC = CGRect(x: 185, y: 0, width: 100, height: 100)
        pane.applyMarqueeSelection(rect: rectC, itemFrames: frames, baseSelection: [items[0].url], additive: true, toggle: false)
        #expect(pane.selectedIDs == Set([items[0].url, items[2].url]))

        // Toggle marquee covering b and c with baseSelection = {a, b} -> {a, c}
        let rectBC = CGRect(x: 95, y: 0, width: 180, height: 100)
        pane.applyMarqueeSelection(rect: rectBC, itemFrames: frames, baseSelection: [items[0].url, items[1].url], additive: false, toggle: true)
        #expect(pane.selectedIDs == Set([items[0].url, items[2].url]))
    }

    @Test("DraggedFileBatch deduplicates URLs while preserving order")
    func dragBatchDeduplication() {
        let a = URL(fileURLWithPath: "/tmp/a.txt")
        let b = URL(fileURLWithPath: "/tmp/b.txt")
        let deduped = DraggedFileBatch.deduplicated([
            DraggedFileBatch(urls: [a, b]),
            DraggedFileBatch(urls: [b, a])
        ])
        #expect(deduped == [a, b])
    }
}

@Suite("Async File Operations, Conflicts & Undo/Redo")
struct FileOperationsTests {
    @Test("Conflict handling supports Replace, Keep Both, Skip, and Apply to All")
    func conflictHandling() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("diver-conflict-\(UUID().uuidString)")
        let srcDir = root.appendingPathComponent("src")
        let dstDir = root.appendingPathComponent("dst")
        try FileManager.default.createDirectory(at: srcDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: dstDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let srcA = srcDir.appendingPathComponent("a.txt")
        let srcB = srcDir.appendingPathComponent("b.txt")
        let dstA = dstDir.appendingPathComponent("a.txt")
        let dstB = dstDir.appendingPathComponent("b.txt")
        try "new-a".write(to: srcA, atomically: true, encoding: .utf8)
        try "new-b".write(to: srcB, atomically: true, encoding: .utf8)
        try "old-a".write(to: dstA, atomically: true, encoding: .utf8)
        try "old-b".write(to: dstB, atomically: true, encoding: .utf8)

        // 1. Replace
        let replaceResult = await FileOps.transferAsync(
            urls: [srcA],
            to: dstDir,
            copy: true,
            onConflict: { _, _, _ in ConflictDecision(.replace) }
        )
        #expect(replaceResult.pairs.count == 1)
        #expect(try String(contentsOf: dstA, encoding: .utf8) == "new-a")

        // 2. Keep Both
        let keepBothResult = await FileOps.transferAsync(
            urls: [srcA],
            to: dstDir,
            copy: true,
            onConflict: { _, _, _ in ConflictDecision(.keepBoth) }
        )
        #expect(keepBothResult.pairs.count == 1)
        #expect(keepBothResult.pairs[0].destination.lastPathComponent == "a 2.txt")

        // 3. Skip with Apply to All (prompt should only fire once for 2 conflicts)
        actor Counter {
            var count = 0
            func inc() { count += 1 }
        }
        let promptCounter = Counter()
        let skipAllResult = await FileOps.transferAsync(
            urls: [srcA, srcB],
            to: dstDir,
            copy: true,
            onConflict: { _, _, _ in
                await promptCounter.inc()
                return ConflictDecision(.skip, applyToAll: true)
            }
        )
        #expect(await promptCounter.count == 1)
        #expect(skipAllResult.skipped.count == 2)
        #expect(try String(contentsOf: dstB, encoding: .utf8) == "old-b")
    }

    @Test("Undo and Redo round-trip for move, rename, and trash")
    func undoRedoRoundTrip() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("diver-undo-\(UUID().uuidString)")
        let dir1 = root.appendingPathComponent("dir1")
        let dir2 = root.appendingPathComponent("dir2")
        try FileManager.default.createDirectory(at: dir1, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: dir2, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let fm = FileManager.default
        let file = dir1.appendingPathComponent("note.txt")
        try "hello".write(to: file, atomically: true, encoding: .utf8)

        // 1. Rename + Undo + Redo
        let renamed = try FileOps.renameResult(url: file, to: "renamed.txt").get()
        let undoRename = await FileOps.executeUndo(.rename(from: file, to: renamed))
        #expect(undoRename.failures.isEmpty)
        #expect(fm.fileExists(atPath: file.path))
        #expect(!fm.fileExists(atPath: renamed.path))

        let redoRename = await FileOps.executeRedo(undoRename.redoOrUndoAction!)
        #expect(redoRename.failures.isEmpty)
        #expect(fm.fileExists(atPath: renamed.path))

        // 2. Move + Undo + Redo
        let moveRes = await FileOps.transferAsync(urls: [renamed], to: dir2, copy: false)
        #expect(moveRes.pairs.count == 1)
        let movedURL = moveRes.pairs[0].destination
        #expect(fm.fileExists(atPath: movedURL.path))

        let undoMove = await FileOps.executeUndo(.move(pairs: moveRes.pairs))
        #expect(undoMove.failures.isEmpty)
        #expect(fm.fileExists(atPath: renamed.path))
        #expect(!fm.fileExists(atPath: movedURL.path))

        let redoMove = await FileOps.executeRedo(undoMove.redoOrUndoAction!)
        #expect(redoMove.failures.isEmpty)
        #expect(fm.fileExists(atPath: movedURL.path))

        // 3. Trash Undo (simulating trashed destination inside tmp so it is hermetic in sandboxed/CI runs)
        let mockTrashDir = root.appendingPathComponent("Trash")
        try fm.createDirectory(at: mockTrashDir, withIntermediateDirectories: true)
        let trashedURL = mockTrashDir.appendingPathComponent(movedURL.lastPathComponent)
        try fm.moveItem(at: movedURL, to: trashedURL)
        #expect(!fm.fileExists(atPath: movedURL.path))

        let undoTrash = await FileOps.executeUndo(.trash(pairs: [FileTransferPair(source: movedURL, destination: trashedURL)]))
        #expect(undoTrash.failures.isEmpty)
        #expect(fm.fileExists(atPath: movedURL.path))
        #expect(!fm.fileExists(atPath: trashedURL.path))

        // 4. FileUndoStack push/pop/redo clearing semantics
        var stack = FileUndoStack(maxDepth: 2)
        let a1 = FileUndoAction.rename(from: file, to: renamed)
        let a2 = FileUndoAction.move(pairs: moveRes.pairs)
        let a3 = FileUndoAction.trash(pairs: [FileTransferPair(source: movedURL, destination: trashedURL)])
        stack.record(a1)
        stack.record(a2)
        stack.record(a3)
        #expect(stack.undoStack.count == 2)
        #expect(stack.popUndo() == a3)
        stack.pushRedo(a3)
        #expect(stack.canRedo)
        stack.record(a1)
        #expect(!stack.canRedo)
    }

    @Test("Config parses return-key-renames and AppIconVariant exposes final 4 icons with migration")
    func configAndAppIcons() {
        let cfg = DiverConfig.parse("return-key-renames = true\n")
        #expect(cfg.returnKeyRenames == true)
        #expect(cfg.serialized().contains("return-key-renames = true"))
        #expect(DiverConfig().appIconKey == "mask-dark")

        let iconIDs = AppIconVariant.allCases.map(\.rawValue)
        #expect(iconIDs == ["mask-dark", "mask-light", "swan-eldritch", "helmet-abyssal"])
        #expect(AppIconVariant.find(id: "swan-ocean") == .swanEldritch)
        #expect(AppIconVariant.find(id: "helmet-coral") == .helmetAbyssal)
        #expect(AppIconVariant.find(id: "mask-dark") == .maskDark)
        #expect(AppIconVariant.find(id: "unknown-icon") == nil)
    }

    @Test("Curated 8 themes, Abyssal Diver default, and legacy theme ID migrations")
    func curatedThemesAndMigration() {
        #expect(DiverTheme.all.count == 8)
        #expect(DiverTheme.darkThemes.count == 5)
        #expect(DiverTheme.lightThemes.count == 3)
        #expect(DiverConfig().themeID == "abyssal-diver")

        #expect(DiverTheme.find(id: "dracula")?.id == "eldritch")
        #expect(DiverTheme.find(id: "tokyo-night")?.id == "abyssal-diver")
        #expect(DiverTheme.find(id: "nord")?.id == "abyssal-diver")
        #expect(DiverTheme.find(id: "kanagawa")?.id == "vesper")
        #expect(DiverTheme.find(id: "kanagawa-wave")?.id == "vesper")
        #expect(DiverTheme.find(id: "everforest")?.id == "vesper")
        #expect(DiverTheme.find(id: "gruvbox-dark")?.id == "vesper")
        #expect(DiverTheme.find(id: "oxocarbon")?.id == "vesper")
        #expect(DiverTheme.find(id: "tokyo-night-day")?.id == "abyssal-daylight")
        #expect(DiverTheme.find(id: "gruvbox-light")?.id == "rose-pine-dawn")
        #expect(DiverTheme.find(id: "nonexistent-theme") == nil)
    }

    @Test("Smart new-pane resolution opens selected folder or falls back to current directory")
    func smartNewSpaceTargetResolution() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("diver-smart-pane-\(UUID().uuidString)")
        let subDir = root.appendingPathComponent("SubFolder")
        let explicitDir = root.appendingPathComponent("ExplicitFolder")
        let fileURL = root.appendingPathComponent("readme.txt")
        try FileManager.default.createDirectory(at: subDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: explicitDir, withIntermediateDirectories: true)
        try "hi".write(to: fileURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: root) }

        let store = DiverStore()
        defer {
            for p in store.root.allPanes { p.stopWatching() }
        }
        let pane = PaneState(url: root)
        defer { pane.stopWatching() }
        let folderItem = FileItem(url: subDir, name: "SubFolder", isDirectory: true, isHidden: false, size: 0, modifiedDate: .now)
        let fileItem = FileItem(url: fileURL, name: "readme.txt", isDirectory: false, isHidden: false, size: 2, modifiedDate: .now)
        pane.items = [folderItem, fileItem]

        // Nothing selected -> falls back to current directory
        #expect(store.resolveNewSpaceURL(from: pane).standardizedFileURL == root.standardizedFileURL)

        // File selected -> falls back to current directory
        pane.select(item: fileItem, modifiers: [])
        #expect(store.resolveNewSpaceURL(from: pane).standardizedFileURL == root.standardizedFileURL)

        // Folder selected -> opens that selected folder
        pane.select(item: folderItem, modifiers: [])
        #expect(store.resolveNewSpaceURL(from: pane).standardizedFileURL == subDir.standardizedFileURL)

        // Explicit folder URL overrides selection
        #expect(store.resolveNewSpaceURL(explicitURL: explicitDir, from: pane).standardizedFileURL == explicitDir.standardizedFileURL)
    }
}
