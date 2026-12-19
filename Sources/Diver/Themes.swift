import SwiftUI
import AppKit

enum IconStyle: String, CaseIterable, Identifiable {
    case tinted = "Theme Tinted"
    case neon = "Neon Outline"
    case minimal = "Minimal Mono"
    case native = "macOS Native"

    var id: String { rawValue }
}

enum AppIconVariant: String, CaseIterable, Identifiable {
    case lookout = "lookout-scuba"
    case maskDark = "mask-dark"
    case maskLight = "mask-light"
    case swanEldritch = "swan-eldritch"
    case helmetAbyssal = "helmet-abyssal"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .lookout: return "Lookout · Scuba"
        case .maskDark: return "Diver Mask · Dark"
        case .maskLight: return "Diver Mask · Light"
        case .swanEldritch: return "Swan Dive · Eldritch"
        case .helmetAbyssal: return "Scuba Helmet · Abyssal"
        }
    }

    var fileName: String {
        switch self {
        case .lookout: return "DiverIcon-Lookout.png"
        case .maskDark: return "DiverIcon-MaskDark.png"
        case .maskLight: return "DiverIcon-MaskLight.png"
        case .swanEldritch: return "DiverIcon-Eldritch.png"
        case .helmetAbyssal: return "DiverIcon-HelmetAbyssal.png"
        }
    }

    static func find(id: String) -> AppIconVariant? {
        let normalized = id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let direct = AppIconVariant(rawValue: normalized) {
            return direct
        }
        switch normalized {
        case "swan-ocean":
            return .swanEldritch
        case "helmet-coral":
            return .helmetAbyssal
        default:
            return nil
        }
    }

    func imageURL() -> URL? {
        var candidates: [URL] = []
        if let resourceURL = Bundle.main.resourceURL {
            candidates.append(resourceURL.appendingPathComponent("Assets/\(fileName)"))
            candidates.append(resourceURL.appendingPathComponent(fileName))
        }
        candidates.append(URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Assets/\(fileName)"))
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    func applyToDock() {
        DispatchQueue.main.async {
            guard let url = self.imageURL(), let img = NSImage(contentsOf: url) else { return }
            NSApp?.applicationIconImage = img
            // Finder supplies the Dock tile after quit. Never modify signed resources.
            let bundle = Bundle.main.bundleURL.resolvingSymlinksInPath()
            guard bundle.pathExtension == "app", bundle.path.hasPrefix("/Applications/") ||
                    bundle.path.hasPrefix(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications").resolvingSymlinksInPath().path + "/") else { return }
            let defaults = UserDefaults.standard
            let key = "finderIconVariant"
            let custom = bundle.appendingPathComponent("Icon\r")
            if defaults.string(forKey: key) == self.rawValue,
               FileManager.default.fileExists(atPath: custom.path) { return }
            if NSWorkspace.shared.setIcon(img, forFile: bundle.path, options: []) {
                defaults.set(self.rawValue, forKey: key)
            } else {
                NSLog("Could not persist Finder icon for %@", bundle.lastPathComponent)
            }
        }
    }
}

struct DiverTheme: Identifiable, Hashable {
    let id: String
    let name: String
    let isLight: Bool
    let background: Color
    let surface: Color
    let sidebar: Color
    let border: Color
    let textPrimary: Color
    let textSecondary: Color
    let accent: Color
    let folderAccent: Color
    let selection: Color

    var accentForeground: Color {
        isLight ? Color.white : Color.black.opacity(0.88)
    }

    init(
        id: String,
        name: String,
        isLight: Bool = false,
        background: Color,
        surface: Color,
        sidebar: Color,
        border: Color,
        textPrimary: Color,
        textSecondary: Color,
        accent: Color,
        folderAccent: Color,
        selection: Color
    ) {
        self.id = id
        self.name = name
        self.isLight = isLight
        self.background = background
        self.surface = surface
        self.sidebar = sidebar
        self.border = border
        self.textPrimary = textPrimary
        self.textSecondary = textSecondary
        self.accent = accent
        self.folderAccent = folderAccent
        self.selection = selection
    }

    static let abyssalDiver = DiverTheme(
        id: "abyssal-diver",
        name: "Abyssal Diver",
        background: Color(hex: "#0A111F"),
        surface: Color(hex: "#111D33"),
        sidebar: Color(hex: "#070C17"),
        border: Color(hex: "#1E324D"),
        textPrimary: Color(hex: "#E6F4FF"),
        textSecondary: Color(hex: "#7FA1C9"),
        accent: Color(hex: "#37F499"),
        folderAccent: Color(hex: "#88B8D0"),
        selection: Color(hex: "#22D3EE").opacity(0.20)
    )

    static let eldritch = DiverTheme(
        id: "eldritch",
        name: "Eldritch",
        background: Color(hex: "#1D1F32"),
        surface: Color(hex: "#262942"),
        sidebar: Color(hex: "#161827"),
        border: Color(hex: "#323449"),
        textPrimary: Color(hex: "#EBFAFA"),
        textSecondary: Color(hex: "#8794DA"),
        accent: Color(hex: "#37F499"),
        folderAccent: Color(hex: "#04D1F9"),
        selection: Color(hex: "#37F499").opacity(0.18)
    )

    static let catppuccinMocha = DiverTheme(
        id: "catppuccin-mocha",
        name: "Catppuccin Mocha",
        background: Color(hex: "#181825"),
        surface: Color(hex: "#222236"),
        sidebar: Color(hex: "#11111B"),
        border: Color(hex: "#313244"),
        textPrimary: Color(hex: "#CDD6F4"),
        textSecondary: Color(hex: "#A6ADC8"),
        accent: Color(hex: "#CBA6F7"),
        folderAccent: Color(hex: "#89B4FA"),
        selection: Color(hex: "#CBA6F7").opacity(0.20)
    )

    static let rosePine = DiverTheme(
        id: "rose-pine",
        name: "Rosé Pine",
        background: Color(hex: "#161420"),
        surface: Color(hex: "#211E32"),
        sidebar: Color(hex: "#110F1A"),
        border: Color(hex: "#2A273F"),
        textPrimary: Color(hex: "#E0DEF4"),
        textSecondary: Color(hex: "#908CAA"),
        accent: Color(hex: "#EBBCBA"),
        folderAccent: Color(hex: "#9CCFD8"),
        selection: Color(hex: "#EBBCBA").opacity(0.18)
    )

    static let einkNight = DiverTheme(
        id: "eink-night",
        name: "E-Ink Night",
        background: Color(hex: "#1A1B19"),
        surface: Color(hex: "#242522"),
        sidebar: Color(hex: "#141513"),
        border: Color(hex: "#32342F"),
        textPrimary: Color(hex: "#D2D0C8"),
        textSecondary: Color(hex: "#919088"),
        accent: Color(hex: "#C8B99B"),
        folderAccent: Color(hex: "#A9B8A3"),
        selection: Color(hex: "#C8B99B").opacity(0.18)
    )

    static let abyssalDaylight = DiverTheme(
        id: "abyssal-daylight",
        name: "Abyssal Daylight",
        isLight: true,
        background: Color(hex: "#EBF2F8"),
        surface: Color(hex: "#FAFCFF"),
        sidebar: Color(hex: "#DFEAF4"),
        border: Color(hex: "#BDD2E6"),
        textPrimary: Color(hex: "#0F223A"),
        textSecondary: Color(hex: "#45607D"),
        accent: Color(hex: "#0F766E"),
        folderAccent: Color(hex: "#0284C7"),
        selection: Color(hex: "#0F766E").opacity(0.16)
    )

    static let rosePineDawn = DiverTheme(
        id: "rose-pine-dawn",
        name: "Rosé Pine Dawn",
        isLight: true,
        background: Color(hex: "#F4ECE3"),
        surface: Color(hex: "#FFFAF3"),
        sidebar: Color(hex: "#EAE0D5"),
        border: Color(hex: "#DFDAD9"),
        textPrimary: Color(hex: "#575279"),
        textSecondary: Color(hex: "#6E6A86"),
        accent: Color(hex: "#9A4D63"),
        folderAccent: Color(hex: "#286983"),
        selection: Color(hex: "#9A4D63").opacity(0.16)
    )

    static let catppuccinLatte = DiverTheme(
        id: "catppuccin-latte",
        name: "Catppuccin Latte",
        isLight: true,
        background: Color(hex: "#E8ECF2"),
        surface: Color(hex: "#F7F9FC"),
        sidebar: Color(hex: "#DCE0E8"),
        border: Color(hex: "#BCC0CC"),
        textPrimary: Color(hex: "#4C4F69"),
        textSecondary: Color(hex: "#6C6F85"),
        accent: Color(hex: "#8839EF"),
        folderAccent: Color(hex: "#1E66F5"),
        selection: Color(hex: "#8839EF").opacity(0.16)
    )

    static let all: [DiverTheme] = [
        .abyssalDiver,
        .eldritch,
        .catppuccinMocha,
        .rosePine,
        .einkNight,
        .abyssalDaylight,
        .rosePineDawn,
        .catppuccinLatte
    ]

    static var darkThemes: [DiverTheme] { all.filter { !$0.isLight } }
    static var lightThemes: [DiverTheme] { all.filter { $0.isLight } }

    static func find(id: String) -> DiverTheme? {
        let normalized = id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let direct = all.first(where: { $0.id == normalized || $0.name.lowercased() == normalized }) {
            return direct
        }
        // Legacy theme ID migration so existing ~/.config/diver/config files continue working seamlessly
        switch normalized {
        case "dracula":
            return .eldritch
        case "tokyo-night", "tokyo night", "nord":
            return .abyssalDiver
        case "vesper", "kanagawa", "kanagawa-wave", "kanagawa wave",
             "everforest", "everforest-dark", "everforest dark",
             "gruvbox-dark", "gruvbox dark", "oxocarbon":
            return .einkNight
        case "tokyo-night-day", "tokyo night day":
            return .abyssalDaylight
        case "gruvbox-light", "gruvbox light":
            return .rosePineDawn
        default:
            return nil
        }
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
