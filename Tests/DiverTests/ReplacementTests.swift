import Foundation
import Testing
@testable import Diver

@Test("Replacing a nonempty folder never discards its children", arguments: [true, false])
func protectDestination(copy: Bool) async throws {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? fm.removeItem(at: root) }
    let src = root.appendingPathComponent("a/report")
    let dest = root.appendingPathComponent("b")
    let original = dest.appendingPathComponent("report/only-copy")
    try fm.createDirectory(at: original.deletingLastPathComponent(), withIntermediateDirectories: true)
    try fm.createDirectory(at: src.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data([1]).write(to: original)
    try Data([2]).write(to: src)
    let result = await FileOps.transferAsync(urls: [src], to: dest, copy: copy,
        onConflict: { _,_,_ in ConflictDecision(.replace) })
    #expect(result.failures.count == 1)
    #expect(try Data(contentsOf: original) == Data([1]))
    #expect(try Data(contentsOf: src) == Data([2]))
    #expect(try fm.contentsOfDirectory(atPath: dest.path) == ["report"])
}

@Test("Workspace round trip preserves split, focus, widths and view mode")
func workspaceRoundTrip() throws {
    let folder = FileManager.default.temporaryDirectory
    let a = PaneState(url: folder), b = PaneState(url: folder)
    defer { a.stopWatching(); b.stopWatching() }
    b.viewMode = .list
    b.scrollWidth = 510
    let split = TileNode.split(id: UUID(), axis: .vertical, ratio: 0.37, first: .leaf(a), second: .leaf(b))
    let saved = SavedWorkspace(name: "Writing", layout: "Scroll", tree: .init(split, focus: b.id))
    let data = try JSONEncoder().encode(saved)
    let decoded = try JSONDecoder().decode(SavedWorkspace.self, from: data)
    var focus: UUID?
    let tree = decoded.tree.build(focus: &focus) { PaneState(url: $0) }
    defer { tree.allPanes.forEach { $0.stopWatching() } }
    guard case .split(_, .vertical, let ratio, _, .leaf(let last)) = tree else {
        Issue.record("Split was lost"); return
    }
    #expect(ratio == 0.37)
    #expect(last.viewMode == .list)
    #expect(last.scrollWidth == 510)
    #expect(last.id == focus)
}
