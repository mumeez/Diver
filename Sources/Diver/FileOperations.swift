import Foundation
import UniformTypeIdentifiers
import SwiftUI

// MARK: - Multi-File Drag & Drop Transferable

extension UTType {
    static let diverFileBatch = UTType(importedAs: "com.mumeez.diver.file-batch", conformingTo: .data)
}

struct DraggedFileBatch: Codable, Hashable, Transferable {
    let urls: [URL]

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .diverFileBatch)
        ProxyRepresentation(
            exporting: { batch in
                batch.urls.first ?? URL(fileURLWithPath: "/")
            },
            importing: { (url: URL) in
                DraggedFileBatch(urls: [url])
            }
        )
    }

    static func deduplicated(_ batches: [DraggedFileBatch]) -> [URL] {
        var seen = Set<URL>()
        var result: [URL] = []
        for url in batches.flatMap(\.urls) {
            let std = url.standardizedFileURL
            if seen.insert(std).inserted {
                result.append(url)
            }
        }
        return result
    }
}

// MARK: - Conflict & Progress Models

enum ConflictResolution: Equatable, Sendable {
    case replace
    case keepBoth
    case skip
    case cancel
}

struct ConflictDecision: Equatable, Sendable {
    let resolution: ConflictResolution
    let applyToAll: Bool

    init(_ resolution: ConflictResolution, applyToAll: Bool = false) {
        self.resolution = resolution
        self.applyToAll = applyToAll
    }
}

struct FileConflictPrompt: Identifiable {
    let id = UUID()
    let sourceURL: URL
    let destinationURL: URL
    let remainingCount: Int
    let isMove: Bool
}

struct ActiveFileOperation: Identifiable, Equatable {
    let id = UUID()
    let title: String
    var currentItemName: String
    var completedItems: Int
    var totalItems: Int
    var isCancelling: Bool = false

    var progress: Double {
        guard totalItems > 0 else { return 0 }
        return min(max(Double(completedItems) / Double(totalItems), 0), 1)
    }
}

struct FileTransferPair: Equatable, Sendable {
    let source: URL
    let destination: URL
}

struct AsyncTransferResult: Sendable {
    var pairs: [FileTransferPair] = []
    var skipped: [URL] = []
    var failures: [(URL, String)] = []
    var wasCancelled: Bool = false

    var succeededSources: [URL] { pairs.map(\.source) }
    var succeededDestinations: [URL] { pairs.map(\.destination) }
}

// MARK: - Undo / Redo Stack

enum FileUndoAction: Equatable, Sendable {
    case rename(from: URL, to: URL)
    case move(pairs: [FileTransferPair])
    case trash(pairs: [FileTransferPair])

    var displayName: String {
        switch self {
        case .rename:
            return "Rename"
        case .move(let pairs):
            return pairs.count == 1 ? "Move" : "Move \(pairs.count) Items"
        case .trash(let pairs):
            return pairs.count == 1 ? "Move to Trash" : "Move \(pairs.count) Items to Trash"
        }
    }
}

struct FileUndoStack {
    private(set) var undoStack: [FileUndoAction] = []
    private(set) var redoStack: [FileUndoAction] = []
    let maxDepth: Int

    init(maxDepth: Int = 50) {
        self.maxDepth = maxDepth
    }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var undoActionName: String? { undoStack.last?.displayName }
    var redoActionName: String? { redoStack.last?.displayName }

    mutating func record(_ action: FileUndoAction) {
        undoStack.append(action)
        if undoStack.count > maxDepth {
            undoStack.removeFirst(undoStack.count - maxDepth)
        }
        redoStack.removeAll()
    }

    mutating func popUndo() -> FileUndoAction? {
        undoStack.popLast()
    }

    mutating func pushUndo(_ action: FileUndoAction) {
        undoStack.append(action)
        if undoStack.count > maxDepth {
            undoStack.removeFirst(undoStack.count - maxDepth)
        }
    }

    mutating func popRedo() -> FileUndoAction? {
        redoStack.popLast()
    }

    mutating func pushRedo(_ action: FileUndoAction) {
        redoStack.append(action)
        if redoStack.count > maxDepth {
            redoStack.removeFirst(redoStack.count - maxDepth)
        }
    }
}

struct UndoExecutionOutcome: Sendable {
    let redoOrUndoAction: FileUndoAction?
    let summary: String
    let failures: [String]
}

// MARK: - Async File Operations

extension FileOps {
    static func transferAsync(
        urls: [URL],
        to destinationDir: URL,
        copy: Bool,
        onProgress: @escaping @MainActor @Sendable (Int, Int, String) -> Void = { _, _, _ in },
        onConflict: @escaping @Sendable (URL, URL, Int) async -> ConflictDecision = { _, _, _ in ConflictDecision(.keepBoth) }
    ) async -> AsyncTransferResult {
        await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            var result = AsyncTransferResult()
            let total = urls.count
            var applyToAllResolution: ConflictResolution?

            transferLoop: for (index, source) in urls.enumerated() {
                if Task.isCancelled {
                    result.wasCancelled = true
                    break transferLoop
                }

                await onProgress(index, total, source.lastPathComponent)

                if isDestination(destinationDir, sameOrInside: source) {
                    result.failures.append((source, FileOpsError.destinationInsideSource(source.lastPathComponent).localizedDescription))
                    continue
                }

                let sameParent = source.deletingLastPathComponent().standardizedFileURL == destinationDir.standardizedFileURL
                if !copy && sameParent {
                    result.skipped.append(source)
                    continue
                }

                let ext = source.pathExtension
                let stem = ext.isEmpty ? source.lastPathComponent : source.deletingPathExtension().lastPathComponent

                let target: URL
                var shouldReplace = false

                if copy && sameParent {
                    // Copying into the same folder behaves like Duplicate (no conflict prompt)
                    target = uniqueURL(in: destinationDir, baseName: "\(stem) copy", ext: ext)
                } else {
                    let desiredTarget = destinationDir.appendingPathComponent(source.lastPathComponent)
                    if fm.fileExists(atPath: desiredTarget.path) {
                        let resolution: ConflictResolution
                        if let cached = applyToAllResolution {
                            resolution = cached
                        } else {
                            let remaining = total - index
                            let decision = await onConflict(source, desiredTarget, remaining)
                            resolution = decision.resolution
                            if decision.applyToAll && resolution != .cancel {
                                applyToAllResolution = resolution
                            }
                        }

                        switch resolution {
                        case .replace:
                            target = desiredTarget
                            shouldReplace = true
                        case .keepBoth:
                            target = uniqueURL(in: destinationDir, baseName: stem, ext: ext)
                        case .skip:
                            result.skipped.append(source)
                            continue
                        case .cancel:
                            result.wasCancelled = true
                            break transferLoop
                        }
                    } else {
                        target = desiredTarget
                    }
                }

                do {
                    if shouldReplace {
                        if copy {
                            let tempTarget = destinationDir.appendingPathComponent(".\(UUID().uuidString).diver-copy-tmp")
                            try fm.copyItem(at: source, to: tempTarget)
                            do {
                                _ = try fm.replaceItemAt(target, withItemAt: tempTarget)
                            } catch {
                                try? fm.removeItem(at: target)
                                try fm.moveItem(at: tempTarget, to: target)
                            }
                        } else {
                            do {
                                _ = try fm.replaceItemAt(target, withItemAt: source)
                            } catch {
                                try fm.removeItem(at: target)
                                try fm.moveItem(at: source, to: target)
                            }
                        }
                    } else {
                        if copy {
                            try fm.copyItem(at: source, to: target)
                        } else {
                            try fm.moveItem(at: source, to: target)
                        }
                    }
                    result.pairs.append(FileTransferPair(source: source, destination: target))
                } catch {
                    result.failures.append((source, error.localizedDescription))
                }
            }

            await onProgress(total, total, "")
            return result
        }.value
    }

    static func trashAsync(
        urls: [URL],
        onProgress: @escaping @MainActor @Sendable (Int, Int, String) -> Void = { _, _, _ in }
    ) async -> AsyncTransferResult {
        await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            var result = AsyncTransferResult()
            let total = urls.count

            for (index, url) in urls.enumerated() {
                if Task.isCancelled {
                    result.wasCancelled = true
                    break
                }
                await onProgress(index, total, url.lastPathComponent)
                do {
                    var resulting: NSURL?
                    try fm.trashItem(at: url, resultingItemURL: &resulting)
                    let trashedURL = (resulting as URL?) ?? url
                    result.pairs.append(FileTransferPair(source: url, destination: trashedURL))
                } catch {
                    result.failures.append((url, error.localizedDescription))
                }
            }

            await onProgress(total, total, "")
            return result
        }.value
    }

    static func duplicateAsync(
        urls: [URL],
        onProgress: @escaping @MainActor @Sendable (Int, Int, String) -> Void = { _, _, _ in }
    ) async -> AsyncTransferResult {
        await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            var result = AsyncTransferResult()
            let total = urls.count

            for (index, source) in urls.enumerated() {
                if Task.isCancelled {
                    result.wasCancelled = true
                    break
                }
                await onProgress(index, total, source.lastPathComponent)
                let dir = source.deletingLastPathComponent()
                let ext = source.pathExtension
                let stem = ext.isEmpty ? source.lastPathComponent : source.deletingPathExtension().lastPathComponent
                let target = uniqueURL(in: dir, baseName: "\(stem) copy", ext: ext)
                do {
                    try fm.copyItem(at: source, to: target)
                    result.pairs.append(FileTransferPair(source: source, destination: target))
                } catch {
                    result.failures.append((source, error.localizedDescription))
                }
            }

            await onProgress(total, total, "")
            return result
        }.value
    }

    static func executeUndo(_ action: FileUndoAction) async -> UndoExecutionOutcome {
        await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            switch action {
            case .rename(let from, let to):
                switch renameResult(url: to, to: from.lastPathComponent) {
                case .success(let restored):
                    return UndoExecutionOutcome(
                        redoOrUndoAction: .rename(from: restored, to: to),
                        summary: "Undid rename",
                        failures: []
                    )
                case .failure(let error):
                    return UndoExecutionOutcome(
                        redoOrUndoAction: nil,
                        summary: "Couldn't undo rename",
                        failures: [error.localizedDescription]
                    )
                }

            case .move(let pairs):
                var undone: [FileTransferPair] = []
                var failures: [String] = []
                for pair in pairs.reversed() {
                    if fm.fileExists(atPath: pair.source.path) {
                        failures.append("\"\(pair.source.lastPathComponent)\" already exists at original location.")
                        continue
                    }
                    do {
                        try fm.moveItem(at: pair.destination, to: pair.source)
                        undone.append(pair)
                    } catch {
                        failures.append(error.localizedDescription)
                    }
                }
                let redoAction: FileUndoAction? = undone.isEmpty ? nil : .move(pairs: undone.reversed())
                return UndoExecutionOutcome(
                    redoOrUndoAction: redoAction,
                    summary: "Undid move of \(undone.count) item\(undone.count == 1 ? "" : "s")",
                    failures: failures
                )

            case .trash(let pairs):
                var restored: [FileTransferPair] = []
                var failures: [String] = []
                for pair in pairs.reversed() {
                    if fm.fileExists(atPath: pair.source.path) {
                        failures.append("\"\(pair.source.lastPathComponent)\" already exists at original location.")
                        continue
                    }
                    do {
                        try fm.moveItem(at: pair.destination, to: pair.source)
                        restored.append(pair)
                    } catch {
                        failures.append(error.localizedDescription)
                    }
                }
                let redoAction: FileUndoAction? = restored.isEmpty ? nil : .trash(pairs: restored.reversed())
                return UndoExecutionOutcome(
                    redoOrUndoAction: redoAction,
                    summary: "Restored \(restored.count) item\(restored.count == 1 ? "" : "s") from Trash",
                    failures: failures
                )
            }
        }.value
    }

    static func executeRedo(_ action: FileUndoAction) async -> UndoExecutionOutcome {
        await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            switch action {
            case .rename(let from, let to):
                switch renameResult(url: from, to: to.lastPathComponent) {
                case .success(let renamed):
                    return UndoExecutionOutcome(
                        redoOrUndoAction: .rename(from: from, to: renamed),
                        summary: "Redid rename",
                        failures: []
                    )
                case .failure(let error):
                    return UndoExecutionOutcome(
                        redoOrUndoAction: nil,
                        summary: "Couldn't redo rename",
                        failures: [error.localizedDescription]
                    )
                }

            case .move(let pairs):
                var redone: [FileTransferPair] = []
                var failures: [String] = []
                for pair in pairs {
                    if fm.fileExists(atPath: pair.destination.path) {
                        failures.append("\"\(pair.destination.lastPathComponent)\" already exists at destination.")
                        continue
                    }
                    do {
                        try fm.moveItem(at: pair.source, to: pair.destination)
                        redone.append(pair)
                    } catch {
                        failures.append(error.localizedDescription)
                    }
                }
                let undoAction: FileUndoAction? = redone.isEmpty ? nil : .move(pairs: redone)
                return UndoExecutionOutcome(
                    redoOrUndoAction: undoAction,
                    summary: "Redid move of \(redone.count) item\(redone.count == 1 ? "" : "s")",
                    failures: failures
                )

            case .trash(let pairs):
                var retrash: [FileTransferPair] = []
                var failures: [String] = []
                for pair in pairs {
                    do {
                        var resulting: NSURL?
                        try fm.trashItem(at: pair.source, resultingItemURL: &resulting)
                        let trashedURL = (resulting as URL?) ?? pair.destination
                        retrash.append(FileTransferPair(source: pair.source, destination: trashedURL))
                    } catch {
                        failures.append(error.localizedDescription)
                    }
                }
                let undoAction: FileUndoAction? = retrash.isEmpty ? nil : .trash(pairs: retrash)
                return UndoExecutionOutcome(
                    redoOrUndoAction: undoAction,
                    summary: "Moved \(retrash.count) item\(retrash.count == 1 ? "" : "s") to Trash",
                    failures: failures
                )
            }
        }.value
    }
}
