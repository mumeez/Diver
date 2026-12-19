import Foundation
import Testing
@testable import Diver

@Test("Dragging into an empty pane preserves contents and respects copy vs move", arguments: [true, false])
func emptyPaneDrop(copy: Bool) async throws {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? fm.removeItem(at: root) }
    let source = root.appendingPathComponent("Left/Parcel.txt")
    let right = root.appendingPathComponent("Right")
    try fm.createDirectory(at: source.deletingLastPathComponent(), withIntermediateDirectories: true)
    try fm.createDirectory(at: right, withIntermediateDirectories: true)
    let bytes = Data("Test parcel".utf8)
    try bytes.write(to: source)
    let encoded = try JSONEncoder().encode(DraggedFileBatch(urls: [source]))
    let batch = try JSONDecoder().decode(DraggedFileBatch.self, from: encoded)
    let urls = DraggedFileBatch.deduplicated([batch, batch])
    #expect(urls.count == 1)
    let result = await FileOps.transferAsync(urls: urls, to: right, copy: copy,
        onConflict: { _, _, _ in ConflictDecision(.skip) })
    #expect(result.failures.isEmpty)
    #expect(try Data(contentsOf: right.appendingPathComponent("Parcel.txt")) == bytes)
    #expect(fm.fileExists(atPath: source.path) == copy)
}
