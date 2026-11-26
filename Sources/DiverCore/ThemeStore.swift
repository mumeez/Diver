import Foundation
import SwiftUI

/// Loads bundled JSON themes and applies the approved appearance rules:
/// follow-system pairs Rosé Pine Moon (dark) with Rosé Pine Dawn (light).
@MainActor
public final class ThemeStore: ObservableObject {
    private enum Key {
        static let selected = "diver.theme.selected"
        static let followsSystem = "diver.theme.followSystem"
        static let dark = "diver.theme.dark"
        static let light = "diver.theme.light"
    }

    @Published public private(set) var themes: [Theme] = []
    @Published public var selectedID: String {
        didSet { defaults.set(selectedID, forKey: Key.selected) }
    }
    @Published public var followsSystem: Bool {
        didSet { defaults.set(followsSystem, forKey: Key.followsSystem) }
    }
    @Published public var darkThemeID: String {
        didSet { defaults.set(darkThemeID, forKey: Key.dark) }
    }
    @Published public var lightThemeID: String {
        didSet { defaults.set(lightThemeID, forKey: Key.light) }
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.selectedID = defaults.string(forKey: Key.selected) ?? "rose-pine-moon"
        self.followsSystem = defaults.object(forKey: Key.followsSystem) as? Bool ?? true
        self.darkThemeID = defaults.string(forKey: Key.dark) ?? "rose-pine-moon"
        self.lightThemeID = defaults.string(forKey: Key.light) ?? "rose-pine-dawn"
        loadThemes()
    }

    public func theme(id: String) -> Theme? {
        themes.first { $0.id == id }
    }

    public func activeTheme(for scheme: ColorScheme) -> Theme {
        let id = followsSystem
            ? (scheme == .dark ? darkThemeID : lightThemeID)
            : selectedID
        return theme(id: id) ?? .fallback
    }

    private func loadThemes() {
        let names = [
            "catppuccin-frappe", "rose-pine-moon", "dracula",
            "gruvbox-dark", "tokyo-night", "rose-pine-dawn"
        ]
        let decoder = JSONDecoder()
        var loaded: [Theme] = []
        for name in names {
            guard let url = Bundle.module.url(
                forResource: name, withExtension: "json", subdirectory: "Themes"
            ), let data = try? Data(contentsOf: url),
               let theme = try? decoder.decode(Theme.self, from: data) else {
                continue
            }
            loaded.append(theme)
        }
        themes = loaded.isEmpty ? [.fallback] : loaded
    }
}
