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
    private var fileDescriptor: CInt = -1
    private var source: DispatchSourceFileSystemObject?
    private var pendingWork: DispatchWorkItem?

    func watch(url: URL, onChange: @escaping () -> Void) {
        stop()
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        fileDescriptor = fd

        let src = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename, .extend, .attrib],
            queue: DispatchQueue.global(qos: .utility)
        )

        src.setEventHandler { [weak self] in
            self?.pendingWork?.cancel()
            let work = DispatchWorkItem {
                onChange()
            }
            self?.pendingWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
        }

        src.setCancelHandler {
            close(fd)
        }

        source = src
        src.resume()
    }

    func stop() {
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
        stop()
    }
}

enum FileOps {
    static func loadDirectory(
        at url: URL,
        showHidden: Bool,
        sortBy: SortOrder = .name,
        ascending: Bool = true
    ) -> [FileItem] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .isDirectoryKey, .isHiddenKey, .fileSizeKey, .contentModificationDateKey
        ]
        guard let urls = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: keys,
            options: showHidden ? [] : [.skipsHiddenFiles]
        ) else {
            return []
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

        return items.sorted { lhs, rhs in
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

    @discardableResult
    static func createFolder(in directory: URL, named name: String = "Untitled Folder") -> URL? {
        let target = uniqueURL(in: directory, baseName: name)
        do {
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
            return target
        } catch {
            print("Diver createFolder error: \(error.localizedDescription)")
            return nil
        }
    }

    @discardableResult
    static func rename(url: URL, to newName: String) -> URL? {
        let cleaned = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, !cleaned.contains("/") else { return nil }
        let target = url.deletingLastPathComponent().appendingPathComponent(cleaned)
        guard target != url else { return url }
        do {
            try FileManager.default.moveItem(at: url, to: target)
            return target
        } catch {
            print("Diver rename error: \(error.localizedDescription)")
            return nil
        }
    }

    static func duplicate(urls: [URL]) -> [URL] {
        let fm = FileManager.default
        var created: [URL] = []
        for source in urls {
            let dir = source.deletingLastPathComponent()
            let ext = source.pathExtension
            let stem = ext.isEmpty ? source.lastPathComponent : source.deletingPathExtension().lastPathComponent
            let target = uniqueURL(in: dir, baseName: "\(stem) copy", ext: ext)
            do {
                try fm.copyItem(at: source, to: target)
                created.append(target)
            } catch {
                print("Diver duplicate error: \(error.localizedDescription)")
            }
        }
        return created
    }

    static func trash(urls: [URL]) {
        let fm = FileManager.default
        for url in urls {
            do {
                try fm.trashItem(at: url, resultingItemURL: nil)
            } catch {
                print("Diver trash error: \(error.localizedDescription)")
            }
        }
    }

    static func transfer(urls: [URL], to destinationDir: URL, copy: Bool) {
        let fm = FileManager.default
        for source in urls {
            guard source != destinationDir else { continue }
            let sameParent = source.deletingLastPathComponent().standardizedFileURL == destinationDir.standardizedFileURL
            if !copy && sameParent { continue }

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
            } catch {
                print("Diver transfer error: \(error.localizedDescription)")
            }
        }
    }

    static func copyPathToPasteboard(_ url: URL) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.path, forType: .string)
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
            let appPath = "/Applications/\(appName).app"
            let sysPath = "/System/Applications/Utilities/\(appName).app"
            let resolvedPath = FileManager.default.fileExists(atPath: appPath) ? appPath
                : (FileManager.default.fileExists(atPath: sysPath) ? sysPath : nil)
            if let resolvedPath {
                let config = NSWorkspace.OpenConfiguration()
                NSWorkspace.shared.open(
                    [dirURL],
                    withApplicationAt: URL(fileURLWithPath: resolvedPath),
                    configuration: config
                )
                return
            }
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = ["-a", "Terminal", dirURL.path]
        try? process.run()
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
