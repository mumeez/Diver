import Foundation

/// Enumerates and sorts one directory. Enumeration happens off the main actor;
/// published state is always mutated on the main actor.
@MainActor
public final class DirectoryStore: ObservableObject {
    public enum SortField: String, CaseIterable, Sendable {
        case name, kind, size, modified
    }

    @Published public var url: URL {
        didSet { Task { await load() } }
    }
    @Published public var showHidden: Bool = false {
        didSet { Task { await load() } }
    }
    @Published public var sort: SortField = .name {
        didSet { applySort() }
    }
    @Published public var sortAscending: Bool = true {
        didSet { applySort() }
    }
    @Published public var filter: String = ""
    @Published public private(set) var isLoading: Bool = false
    @Published public private(set) var items: [FileItem] = []

    private var allItems: [FileItem] = []
    private var loadGeneration = 0

    public init(url: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.url = url
        Task { await load() }
    }

    public func refresh() {
        Task { await load() }
    }

    public var visibleItems: [FileItem] {
        let query = filter.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return items }
        return items.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    public func load() async {
        loadGeneration += 1
        let generation = loadGeneration
        isLoading = true
        let target = url
        let includeHidden = showHidden
        let result = await Task.detached(priority: .userInitiated) { () -> [FileItem] in
            let fm = FileManager.default
            let keys: [URLResourceKey] = [
                .nameKey, .fileSizeKey, .contentModificationDateKey, .isDirectoryKey
            ]
            let options: FileManager.DirectoryEnumerationOptions = includeHidden ? [] : [.skipsHiddenFiles]
            guard let urls = try? fm.contentsOfDirectory(
                at: target, includingPropertiesForKeys: keys, options: options
            ) else { return [] }

            return urls.compactMap { url in
                let values = try? url.resourceValues(forKeys: Set(keys))
                return FileItem(
                    url: url,
                    isDirectory: values?.isDirectory ?? false,
                    size: Int64(values?.fileSize ?? 0),
                    modified: values?.contentModificationDate
                )
            }
        }.value
        guard generation == loadGeneration else { return }
        allItems = result
        applySort()
        isLoading = false
    }

    private func applySort() {
        let ascending = sortAscending
        items = allItems.sorted { a, b in
            if a.isDirectory != b.isDirectory { return a.isDirectory }
            let result: Bool
            switch sort {
            case .name:
                result = a.name.localizedStandardCompare(b.name) == .orderedAscending
            case .kind:
                result = a.kind.localizedStandardCompare(b.kind) == .orderedAscending
            case .size:
                result = a.size < b.size
            case .modified:
                result = (a.modified ?? .distantPast) < (b.modified ?? .distantPast)
            }
            return ascending ? result : !result
        }
    }
}
