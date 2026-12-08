import Foundation
import AppKit

enum SortOrder: String, CaseIterable, Identifiable {
    case name = "Name"
    case dateModified = "Date Modified"
    case size = "Size"
    case kind = "Kind"

    var id: String { rawValue }

    var configKey: String {
        switch self {
        case .name: return "name"
        case .dateModified: return "date"
        case .size: return "size"
        case .kind: return "kind"
        }
    }
}

struct FileItem: Identifiable, Hashable {
    let url: URL
    let name: String
    let isDirectory: Bool
    let isHidden: Bool
    let size: Int64
    let modifiedDate: Date

    var id: URL { url }

    var fileExtension: String {
        url.pathExtension.lowercased()
    }

    var isImage: Bool {
        !isDirectory && Self.imageExtensions.contains(fileExtension)
    }

    var isVideo: Bool {
        !isDirectory && Self.videoExtensions.contains(fileExtension)
    }

    var isPDF: Bool {
        !isDirectory && fileExtension == "pdf"
    }

    var isTextPreviewable: Bool {
        !isDirectory && Self.textExtensions.contains(fileExtension)
    }

    var supportsThumbnail: Bool {
        isImage || isVideo || isPDF
    }

    static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "heic", "heif", "tiff", "tif", "bmp", "icns", "ico"
    ]

    static let videoExtensions: Set<String> = [
        "mp4", "mov", "m4v", "mkv", "avi", "webm"
    ]

    static let textExtensions: Set<String> = [
        "swift", "rs", "py", "js", "ts", "tsx", "jsx", "c", "h", "cpp", "hpp",
        "lua", "sh", "zsh", "fish", "bash", "json", "toml", "yaml", "yml",
        "xml", "conf", "ini", "md", "txt", "css", "html", "sql", "env", "gitignore", "makefile"
    ]

    var sfSymbol: String {
        if isDirectory { return "folder.fill" }
        switch fileExtension {
        case "swift", "rs", "py", "js", "ts", "tsx", "jsx", "c", "cpp", "lua", "sh", "zsh", "fish":
            return "chevron.left.forwardslash.chevron.right"
        case "json", "toml", "yaml", "yml", "xml", "conf", "ini":
            return "gearshape.2"
        case "md", "txt", "rtf":
            return "doc.text"
        case "png", "jpg", "jpeg", "gif", "webp", "svg", "heic", "icns":
            return "photo"
        case "mp4", "mov", "m4v", "mkv", "avi", "webm":
            return "film"
        case "mp3", "wav", "flac", "m4a", "aac", "ogg":
            return "waveform"
        case "zip", "tar", "gz", "7z", "dmg", "pkg", "xz":
            return "archivebox"
        case "pdf":
            return "doc.richtext"
        case "app":
            return "app.badge"
        default:
            return "doc"
        }
    }
}

final class DirectoryWatcher {
    private let queue = DispatchQueue(label: "com.mumeez.diver.directoryWatcher", qos: .utility)
    private var fileDescriptor: CInt = -1
    private var source: DispatchSourceFileSystemObject?
    private var pendingWork: DispatchWorkItem?

    func watch(url: URL, onChange: @escaping () -> Void) {
        queue.async { [weak self] in
            guard let self else { return }
            self.stopLocked()
            let fd = open(url.path, O_EVTONLY)
            guard fd >= 0 else { return }
            self.fileDescriptor = fd

            let src = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd,
                eventMask: [.write, .delete, .rename, .extend, .attrib],
                queue: self.queue
            )

            src.setEventHandler { [weak self] in
                guard let self else { return }
                self.pendingWork?.cancel()
                let work = DispatchWorkItem {
                    onChange()
                }
                self.pendingWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
            }

            src.setCancelHandler {
                close(fd)
            }

            self.source = src
            src.resume()
        }
    }

    func stop() {
        queue.async { [weak self] in
            self?.stopLocked()
        }
    }

    private func stopLocked() {
        pendingWork?.cancel()
        pendingWork = nil
        if let src = source {
            src.cancel()
            source = nil
            fileDescriptor = -1
        } else if fileDescriptor >= 0 {
            close(fileDescriptor)
            fileDescriptor = -1
        }
    }

    deinit {
        pendingWork?.cancel()
        if let src = source {
            src.cancel()
        } else if fileDescriptor >= 0 {
            close(fileDescriptor)
        }
    }
}

struct TransferResult {
    var succeeded: [URL] = []
    var failures: [(URL, String)] = []
}

enum FileOpsError: LocalizedError {
    case invalidName(String)
    case destinationInsideSource(String)

    var errorDescription: String? {
        switch self {
        case .invalidName(let msg): return msg
        case .destinationInsideSource(let name): return "Can't move or copy \"\(name)\" into itself."
        }
    }
}

enum FileOps {
    static func loadDirectoryResult(
        at url: URL,
        showHidden: Bool,
        sortBy: SortOrder = .name,
        ascending: Bool = true
    ) -> Result<[FileItem], Error> {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .isDirectoryKey, .isHiddenKey, .fileSizeKey, .contentModificationDateKey
        ]
        let urls: [URL]
        do {
            urls = try fm.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: keys,
                options: showHidden ? [] : [.skipsHiddenFiles]
            )
        } catch {
            return .failure(error)
        }

        let items: [FileItem] = urls.compactMap { itemURL in
            let values = try? itemURL.resourceValues(forKeys: Set(keys))
            return FileItem(
                url: itemURL,
                name: itemURL.lastPathComponent,
                isDirectory: values?.isDirectory ?? false,
                isHidden: values?.isHidden ?? false,
                size: Int64(values?.fileSize ?? 0),
                modifiedDate: values?.contentModificationDate ?? .distantPast
            )
        }

        let sorted = items.sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory {
                return lhs.isDirectory && !rhs.isDirectory
            }
            let ordered: Bool
            switch sortBy {
            case .name:
                ordered = lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            case .dateModified:
                if lhs.modifiedDate == rhs.modifiedDate {
                    ordered = lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
                } else {
                    ordered = lhs.modifiedDate < rhs.modifiedDate
                }
            case .size:
                if lhs.size == rhs.size {
                    ordered = lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
                } else {
                    ordered = lhs.size < rhs.size
                }
            case .kind:
                let lExt = lhs.fileExtension
                let rExt = rhs.fileExtension
                if lExt == rExt {
                    ordered = lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
                } else {
                    ordered = lExt.localizedStandardCompare(rExt) == .orderedAscending
                }
            }
            return ascending ? ordered : !ordered
        }
        return .success(sorted)
    }

    static func loadDirectory(
        at url: URL,
        showHidden: Bool,
        sortBy: SortOrder = .name,
        ascending: Bool = true
    ) -> [FileItem] {
        (try? loadDirectoryResult(at: url, showHidden: showHidden, sortBy: sortBy, ascending: ascending).get()) ?? []
    }

    static func uniqueURL(in directory: URL, baseName: String, ext: String = "") -> URL {
        let fm = FileManager.default
        let initialName = ext.isEmpty ? baseName : "\(baseName).\(ext)"
        var candidate = directory.appendingPathComponent(initialName)
        var counter = 2
        while fm.fileExists(atPath: candidate.path) {
            let nextName = ext.isEmpty ? "\(baseName) \(counter)" : "\(baseName) \(counter).\(ext)"
            candidate = directory.appendingPathComponent(nextName)
            counter += 1
        }
        return candidate
    }

    static func isValidFileName(_ name: String) -> Bool {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty,
              cleaned != ".",
              cleaned != "..",
              !cleaned.contains("/"),
              !cleaned.contains(":"),
              !cleaned.contains("\0") else {
            return false
        }
        return true
    }

    static func isDestination(_ destinationDir: URL, sameOrInside source: URL) -> Bool {
        let srcPath = source.resolvingSymlinksInPath().standardizedFileURL.path
        let dstPath = destinationDir.resolvingSymlinksInPath().standardizedFileURL.path
        if dstPath == srcPath { return true }
        let prefix = srcPath.hasSuffix("/") ? srcPath : srcPath + "/"
        return dstPath.hasPrefix(prefix)
    }

    static func createFolderResult(in directory: URL, named name: String = "Untitled Folder") -> Result<URL, Error> {
        let target = uniqueURL(in: directory, baseName: name)
        do {
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
            return .success(target)
        } catch {
            return .failure(error)
        }
    }

    @discardableResult
    static func createFolder(in directory: URL, named name: String = "Untitled Folder") -> URL? {
        try? createFolderResult(in: directory, named: name).get()
    }

    static func renameResult(url: URL, to newName: String) -> Result<URL, Error> {
        let cleaned = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isValidFileName(cleaned) else {
            return .failure(FileOpsError.invalidName("Invalid name \"\(cleaned)\"."))
        }
        if url.lastPathComponent == cleaned {
            return .success(url)
        }
        let parent = url.deletingLastPathComponent()
        let target = parent.appendingPathComponent(cleaned)
        let fm = FileManager.default
        do {
            // Handle case-only rename on case-insensitive APFS
            if url.lastPathComponent.lowercased() == cleaned.lowercased() {
                let temp = parent.appendingPathComponent(".\(UUID().uuidString).diver-rename-tmp")
                try fm.moveItem(at: url, to: temp)
                do {
                    try fm.moveItem(at: temp, to: target)
                } catch {
                    try? fm.moveItem(at: temp, to: url)
                    throw error
                }
            } else {
                try fm.moveItem(at: url, to: target)
            }
            return .success(target)
        } catch {
            return .failure(error)
        }
    }

    @discardableResult
    static func rename(url: URL, to newName: String) -> URL? {
        try? renameResult(url: url, to: newName).get()
    }

    static func duplicateResult(urls: [URL]) -> TransferResult {
        let fm = FileManager.default
        var result = TransferResult()
        for source in urls {
            let dir = source.deletingLastPathComponent()
            let ext = source.pathExtension
            let stem = ext.isEmpty ? source.lastPathComponent : source.deletingPathExtension().lastPathComponent
            let target = uniqueURL(in: dir, baseName: "\(stem) copy", ext: ext)
            do {
                try fm.copyItem(at: source, to: target)
                result.succeeded.append(target)
            } catch {
                result.failures.append((source, error.localizedDescription))
            }
        }
        return result
    }

    static func duplicate(urls: [URL]) -> [URL] {
        duplicateResult(urls: urls).succeeded
    }

    static func trashResult(urls: [URL]) -> TransferResult {
        let fm = FileManager.default
        var result = TransferResult()
        for url in urls {
            do {
                try fm.trashItem(at: url, resultingItemURL: nil)
                result.succeeded.append(url)
            } catch {
                result.failures.append((url, error.localizedDescription))
            }
        }
        return result
    }

    static func trash(urls: [URL]) {
        _ = trashResult(urls: urls)
    }

    static func transferResult(urls: [URL], to destinationDir: URL, copy: Bool) -> TransferResult {
        let fm = FileManager.default
        var result = TransferResult()
        for source in urls {
            if isDestination(destinationDir, sameOrInside: source) {
                result.failures.append((source, FileOpsError.destinationInsideSource(source.lastPathComponent).localizedDescription))
                continue
            }

            let sameParent = source.deletingLastPathComponent().standardizedFileURL == destinationDir.standardizedFileURL
            if !copy && sameParent {
                result.succeeded.append(source)
                continue
            }

            let ext = source.pathExtension
            let stem = ext.isEmpty ? source.lastPathComponent : source.deletingPathExtension().lastPathComponent
            let target = sameParent
                ? uniqueURL(in: destinationDir, baseName: "\(stem) copy", ext: ext)
                : uniqueURL(in: destinationDir, baseName: stem, ext: ext)

            do {
                if copy {
                    try fm.copyItem(at: source, to: target)
                } else {
                    try fm.moveItem(at: source, to: target)
                }
                result.succeeded.append(source)
            } catch {
                result.failures.append((source, error.localizedDescription))
            }
        }
        return result
    }

    static func transfer(urls: [URL], to destinationDir: URL, copy: Bool) {
        _ = transferResult(urls: urls, to: destinationDir, copy: copy)
    }

    static func copyPathToPasteboard(_ url: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.path, forType: .string)
    }

    static func sanitizeAppName(_ raw: String) -> String? {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.lowercased().hasSuffix(".app") {
            cleaned = String(cleaned.dropLast(4))
        }
        guard !cleaned.isEmpty,
              !cleaned.contains("/"),
              !cleaned.contains("\\"),
              !cleaned.contains(".."),
              !cleaned.contains("\0") else {
            return nil
        }
        return cleaned
    }

    private static func resolveApplicationURL(named appName: String) -> URL? {
        guard let safeName = sanitizeAppName(appName) else { return nil }
        let fm = FileManager.default
        let searchDirs = [
            URL(fileURLWithPath: "/Applications"),
            fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications"),
            URL(fileURLWithPath: "/System/Applications/Utilities"),
            URL(fileURLWithPath: "/System/Applications")
        ]

        // Direct exact check first
        for dir in searchDirs {
            let direct = dir.appendingPathComponent("\(safeName).app")
            if fm.fileExists(atPath: direct.path) {
                return direct
            }
        }

        // Case-insensitive match (e.g. "Kitty" -> "kitty.app")
        let targetLower = "\(safeName.lowercased()).app"
        for dir in searchDirs {
            if let entries = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]),
               let match = entries.first(where: { $0.lastPathComponent.lowercased() == targetLower }) {
                return match
            }
        }
        return nil
    }

    static func openInTerminal(url: URL, preferredApp: String = "Ghostty") {
        let dirURL: URL
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            dirURL = url
        } else {
            dirURL = url.deletingLastPathComponent()
        }

        let candidates = [preferredApp, "Ghostty", "WezTerm", "iTerm", "Terminal"]
        for appName in candidates {
            if let appURL = resolveApplicationURL(named: appName) {
                let config = NSWorkspace.OpenConfiguration()
                NSWorkspace.shared.open([dirURL], withApplicationAt: appURL, configuration: config)
                return
            }
        }

        if let terminalURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") {
            NSWorkspace.shared.open([dirURL], withApplicationAt: terminalURL, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    static func revealInFinder(urls: [URL]) {
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }

    static func mountedVolumes() -> [URL] {
        FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: [.volumeNameKey],
            options: [.skipHiddenVolumes]
        ) ?? []
    }
}
