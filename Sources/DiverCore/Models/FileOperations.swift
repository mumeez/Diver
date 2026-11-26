import Foundation

/// Minimal, safe file operations for the M1 scaffold. No operation silently
/// overwrites an existing file: collisions get a ` copy` suffix.
@MainActor
public final class FileOperations: ObservableObject {
    @Published public var message: String?

    public init() {}

    public func copy(_ urls: [URL], to directory: URL) {
        _ = perform(urls, to: directory, copy: true)
    }

    public func move(_ urls: [URL], to directory: URL, copy: Bool = false) {
        _ = perform(urls, to: directory, copy: copy)
    }

    public func trash(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        var failures: [String] = []
        for url in urls {
            do {
                try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            } catch {
                failures.append(url.lastPathComponent)
            }
        }
        message = failures.isEmpty
            ? "Moved \(urls.count) item\(urls.count == 1 ? "" : "s") to Trash"
            : "Failed to trash: \(failures.joined(separator: ", "))"
    }

    public func newFolder(in directory: URL, named name: String) {
        let candidate = uniqueDestination(in: directory, named: name)
        do {
            try FileManager.default.createDirectory(at: candidate, withIntermediateDirectories: false)
            message = "Created \(candidate.lastPathComponent)"
        } catch {
            message = "Could not create folder: \(error.localizedDescription)"
        }
    }

    public func duplicate(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        var failures: [String] = []
        for url in urls {
            failures.append(contentsOf: perform([url], to: url.deletingLastPathComponent(), copy: true))
        }
        message = failures.isEmpty
            ? "Duplicated \(urls.count) item\(urls.count == 1 ? "" : "s")"
            : "Failed to duplicate: \(failures.joined(separator: ", "))"
    }

    public func rename(_ url: URL, to proposedName: String) {
        let trimmed = proposedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            message = "Name cannot be empty"
            return
        }
        guard trimmed != ".", trimmed != "..",
              !trimmed.contains("/"), !trimmed.contains(":") else {
            message = "Name contains invalid characters"
            return
        }
        let ext = url.pathExtension
        let name = ext.isEmpty || trimmed.hasSuffix(".\(ext)") ? trimmed : "\(trimmed).\(ext)"
        guard name != url.lastPathComponent else {
            message = "Name unchanged"
            return
        }
        let destination = uniqueDestination(in: url.deletingLastPathComponent(), named: name)
        do {
            try FileManager.default.moveItem(at: url, to: destination)
            message = "Renamed to \(destination.lastPathComponent)"
        } catch {
            message = "Could not rename: \(error.localizedDescription)"
        }
    }

    @discardableResult
    private func perform(_ urls: [URL], to directory: URL, copy: Bool) -> [String] {
        guard !urls.isEmpty else { return [] }
        var failures: [String] = []
        for url in urls {
            let destination = uniqueDestination(for: url, in: directory)
            do {
                if copy {
                    try FileManager.default.copyItem(at: url, to: destination)
                } else {
                    try FileManager.default.moveItem(at: url, to: destination)
                }
            } catch {
                failures.append(url.lastPathComponent)
            }
        }
        let verb = copy ? "Copied" : "Moved"
        message = failures.isEmpty
            ? "\(verb) \(urls.count) item\(urls.count == 1 ? "" : "s") to \(directory.lastPathComponent)"
            : "Failed \(verb.lowercased()): \(failures.joined(separator: ", "))"
        return failures
    }

    private func uniqueDestination(for url: URL, in directory: URL) -> URL {
        uniqueDestination(in: directory, named: url.lastPathComponent)
    }

    private func uniqueDestination(in directory: URL, named name: String) -> URL {
        let fm = FileManager.default
        let original = directory.appendingPathComponent(name)
        if !fm.fileExists(atPath: original.path) { return original }

        let ext = (name as NSString).pathExtension
        let base = (name as NSString).deletingPathExtension
        for index in 0..<1000 {
            let suffix = index == 0 ? " copy" : " copy \(index + 1)"
            let filename = ext.isEmpty ? base + suffix : "\(base)\(suffix).\(ext)"
            let candidate = directory.appendingPathComponent(filename)
            if !fm.fileExists(atPath: candidate.path) { return candidate }
        }
        return directory.appendingPathComponent(UUID().uuidString)
    }
}
