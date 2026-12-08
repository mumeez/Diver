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
}
