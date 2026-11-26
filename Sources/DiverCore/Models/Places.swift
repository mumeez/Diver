import Foundation

public struct Place: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let url: URL
    public let symbol: String
}

public enum Places {
    public static func defaults() -> [Place] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let candidates: [(String, URL, String)] = [
            ("Home", home, "house"),
            ("Desktop", fm.urls(for: .desktopDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Desktop"), "rectangle.on.rectangle"),
            ("Documents", fm.urls(for: .documentDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Documents"), "doc"),
            ("Downloads", fm.urls(for: .downloadsDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Downloads"), "arrow.down.to.line"),
            ("Applications", fm.urls(for: .applicationDirectory, in: .localDomainMask).first ?? URL(fileURLWithPath: "/Applications"), "app.dashed"),
            ("Music", fm.urls(for: .musicDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Music"), "music.note"),
            ("Pictures", fm.urls(for: .picturesDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Pictures"), "photo"),
            ("Movies", fm.urls(for: .moviesDirectory, in: .userDomainMask).first ?? home.appendingPathComponent("Movies"), "film"),
            ("iCloud Drive", home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs"), "icloud")
        ]
        return candidates.compactMap { name, url, symbol in
            guard fm.fileExists(atPath: url.path) else { return nil }
            return Place(id: url.path, name: name, url: url, symbol: symbol)
        }
    }

    public static func volumes() -> [Place] {
        guard let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]
        ) else { return [] }
        return urls
            .filter { $0.path.hasPrefix("/Volumes/") }
            .map { Place(id: $0.path, name: $0.lastPathComponent, url: $0, symbol: "externaldrive") }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
