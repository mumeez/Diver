import Foundation
import os

struct DiverConfig {
    private static let logger = Logger(subsystem: "com.mumeez.diver", category: "config")
    var themeID: String = DiverTheme.abyssalDiver.id
    var iconStyleKey: String = "tinted"
    var iconSize: CGFloat = 48
    var appIconKey: String = AppIconVariant.maskDark.rawValue
    var layoutModeKey: String = "dwindle"
    var defaultViewModeKey: String = "grid"
    var startupSpaces: Int = 1
    var startupPath: String = "~"
    var windowOpacity: Double = 1.0
    var showSidebar: Bool = true
    var showHiddenFiles: Bool = false
    var showPreview: Bool = true
    var showThumbnails: Bool = true
    var sortKey: String = "name"
    var sortAscending: Bool = true
    var returnKeyRenames: Bool = false
    var terminalApp: String = "Ghostty"
    var pinnedPaths: [String] = []

    static var configURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/diver/config")
    }

    static func load() -> DiverConfig {
        let url = configURL
        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            let config = DiverConfig()
            config.save()
            return config
        }
        return parse(content)
    }

    static func parse(_ content: String) -> DiverConfig {
        var config = DiverConfig()

        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            guard let eqIdx = line.firstIndex(of: "=") else { continue }
            let key = line[..<eqIdx].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: eqIdx)...].trimmingCharacters(in: .whitespaces)

            switch key {
            case "theme":
                if !value.isEmpty { config.themeID = value }
            case "icon-style":
                config.iconStyleKey = value.lowercased()
            case "icon-size":
                if let size = Double(value) {
                    config.iconSize = CGFloat(min(max(size, 32), 84))
                }
            case "app-icon":
                config.appIconKey = value.lowercased()
            case "layout-mode":
                let normalized = value.lowercased()
                if normalized == "float" {
                    Self.logger.warning("Config 'layout-mode = float' is no longer supported; falling back to 'dwindle'.")
                    config.layoutModeKey = "dwindle"
                } else {
                    config.layoutModeKey = normalized
                }
            case "default-view-mode":
                config.defaultViewModeKey = value.lowercased()
            case "startup-spaces":
                if let count = Int(value) {
                    config.startupSpaces = min(max(count, 1), 4)
                }
            case "startup-path":
                if !value.isEmpty { config.startupPath = value }
            case "window-opacity":
                if let opacity = Double(value) {
                    config.windowOpacity = min(max(opacity, 0.78), 1.0)
                }
            case "show-sidebar":
                config.showSidebar = parseBool(value, default: true)
            case "show-hidden":
                config.showHiddenFiles = parseBool(value, default: false)
            case "show-preview":
                config.showPreview = parseBool(value, default: true)
            case "show-thumbnails":
                config.showThumbnails = parseBool(value, default: true)
            case "sort-by":
                config.sortKey = value.lowercased()
            case "sort-ascending":
                config.sortAscending = parseBool(value, default: true)
            case "return-key-renames", "rename-on-return":
                config.returnKeyRenames = parseBool(value, default: false)
            case "terminal":
                if let safeTerminal = FileOps.sanitizeAppName(value) {
                    config.terminalApp = safeTerminal
                }
            case "pinned":
                if !value.isEmpty { config.pinnedPaths.append(value) }
            default:
                break
            }
        }
        return config
    }

    static func sanitizeConfigValue(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\0", with: "")
            .trimmingCharacters(in: .whitespaces)
    }

    func serialized() -> String {
        let safeTheme = Self.sanitizeConfigValue(themeID)
        let safeIcon = Self.sanitizeConfigValue(appIconKey)
        let safeStyle = Self.sanitizeConfigValue(iconStyleKey)
        let safeLayout = Self.sanitizeConfigValue(layoutModeKey)
        let safeView = Self.sanitizeConfigValue(defaultViewModeKey)
        let safeStartupPath = Self.sanitizeConfigValue(startupPath)
        let safeSort = Self.sanitizeConfigValue(sortKey)
        let safeTerminal = FileOps.sanitizeAppName(terminalApp) ?? "Ghostty"

        var lines: [String] = [
            "# Diver configuration (~/.config/diver/config)",
            "# Ghostty-style key = value settings — press Cmd+Shift+, in Diver to hot-reload",
            "",
            "theme = \(safeTheme)",
            "app-icon = \(safeIcon)",
            "icon-style = \(safeStyle)",
            "icon-size = \(Int(iconSize.rounded()))",
            "window-opacity = \(String(format: "%.2f", windowOpacity))",
            "layout-mode = \(safeLayout)",
            "default-view-mode = \(safeView)",
            "startup-spaces = \(min(max(startupSpaces, 1), 4))",
            "startup-path = \(safeStartupPath.isEmpty ? "~" : safeStartupPath)",
            "show-sidebar = \(showSidebar)",
            "show-hidden = \(showHiddenFiles)",
            "show-preview = \(showPreview)",
            "show-thumbnails = \(showThumbnails)",
            "sort-by = \(safeSort)",
            "sort-ascending = \(sortAscending)",
            "return-key-renames = \(returnKeyRenames)",
            "terminal = \(safeTerminal)"
        ]

        let cleanPinned = pinnedPaths.map(Self.sanitizeConfigValue).filter { !$0.isEmpty }
        if !cleanPinned.isEmpty {
            lines.append("")
            lines.append("# Pinned sidebar folders")
            for path in cleanPinned {
                lines.append("pinned = \(path)")
            }
        }

        return lines.joined(separator: "\n") + "\n"
    }

    func save() {
        let url = Self.configURL
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? serialized().write(to: url, atomically: true, encoding: .utf8)
    }

    private static func parseBool(_ value: String, default fallback: Bool) -> Bool {
        switch value.lowercased() {
        case "true", "yes", "1", "on": return true
        case "false", "no", "0", "off": return false
        default: return fallback
        }
    }

    static func iconStyle(from key: String) -> IconStyle {
        switch key.lowercased() {
        case "tinted", "theme tinted": return .tinted
        case "neon", "neon outline": return .neon
        case "minimal", "minimal mono": return .minimal
        case "native", "macos native": return .native
        default: return .tinted
        }
    }

    static func key(for style: IconStyle) -> String {
        switch style {
        case .tinted: return "tinted"
        case .neon: return "neon"
        case .minimal: return "minimal"
        case .native: return "native"
        }
    }

    static func layoutMode(from key: String) -> LayoutMode {
        switch key.lowercased() {
        case "scroll":
            return .scroll
        case "dwindle", "tile":
            return .tile
        case "float":
            Self.logger.warning("Config 'layout-mode = float' is no longer supported; falling back to 'dwindle'.")
            return .tile
        default:
            return .tile
        }
    }

    static func viewMode(from key: String) -> ViewMode {
        key.lowercased() == "list" ? .list : .grid
    }

    static func sortOrder(from key: String) -> SortOrder {
        switch key.lowercased() {
        case "date", "modified": return .dateModified
        case "size": return .size
        case "kind", "type": return .kind
        default: return .name
        }
    }

    static func resolvedURL(from path: String) -> URL {
        let expanded = (path as NSString).expandingTildeInPath
        let url = URL(fileURLWithPath: expanded)
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            return url
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }
}
