import Foundation
import Testing
@testable import DiverCore

@MainActor
struct FileOperationsTests {
    private func makeSandbox() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("diver-tests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func renamingToTheSameNameDoesNotDuplicate() throws {
        let dir = makeSandbox()
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("note.txt")
        try Data("hello".utf8).write(to: file)

        let operations = FileOperations()
        operations.rename(file, to: "note.txt")

        #expect(operations.message == "Name unchanged")
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(!FileManager.default.fileExists(atPath: dir.appendingPathComponent("note copy.txt").path))
    }

    @Test func renameRejectsPathSeparators() throws {
        let dir = makeSandbox()
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("note.txt")
        try Data("hello".utf8).write(to: file)

        let operations = FileOperations()
        operations.rename(file, to: "../escaped.txt")

        #expect(operations.message == "Name contains invalid characters")
        #expect(FileManager.default.fileExists(atPath: file.path))
        #expect(!FileManager.default.fileExists(atPath: dir.deletingLastPathComponent().appendingPathComponent("escaped.txt").path))
    }

    @Test func duplicateUsesCopySuffix() throws {
        let dir = makeSandbox()
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("note.txt")
        try Data("hello".utf8).write(to: file)

        let operations = FileOperations()
        operations.duplicate([file])

        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("note copy.txt").path))
        #expect(operations.message == "Duplicated 1 item")
    }
}
