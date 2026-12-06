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
    case swanOcean = "swan-ocean"
    case swanEldritch = "swan-eldritch"
    case helmetCoral = "helmet-coral"
    case helmetAbyssal = "helmet-abyssal"
    case maskDark = "mask-dark"
    case maskLight = "mask-light"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .swanOcean: return "Swan Dive · Ocean"
        case .swanEldritch: return "Swan Dive · Eldritch"
        case .helmetCoral: return "Scuba Helmet · Coral"
        case .helmetAbyssal: return "Scuba Helmet · Abyssal"
        case .maskDark: return "Diver Mask · Dark"
        case .maskLight: return "Diver Mask · Light"
        }
    }

    var subtitle: String {
        switch self {
        case .swanOcean: return "Cyan-to-violet gradient with filled swan-dive mark"
        case .swanEldritch: return "Deep Eldritch slate with glowing filled swan-dive mark"
        case .helmetCoral: return "Ocean cyan-to-coral gradient with bold deep-sea helmet"
        case .helmetAbyssal: return "Abyssal dark navy with bold glowing helmet"
        case .maskDark: return "Solid dark backdrop with oversized gradient-outline mask"
        case .maskLight: return "Solid light backdrop with oversized gradient-outline mask"
        }
    }

    var fileName: String {
        switch self {
        case .swanOcean: return "DiverIcon.png"
        case .swanEldritch: return "DiverIcon-Eldritch.png"
        case .helmetCoral: return "DiverIcon-HelmetCoral.png"
        case .helmetAbyssal: return "DiverIcon-HelmetAbyssal.png"
        case .maskDark: return "DiverIcon-MaskDark.png"
        case .maskLight: return "DiverIcon-MaskLight.png"
        }
    }

    func imageURL() -> URL? {
        var candidates: [URL] = []
        if let resourceURL = Bundle.main.resourceURL {
            candidates.append(resourceURL.appendingPathComponent("Assets/\(fileName)"))
            candidates.append(resourceURL.appendingPathComponent(fileName))
        }
        candidates.append(URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("Assets/\(fileName)"))
        candidates.append(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Projects/Diver/Assets/\(fileName)"))
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }

    func applyToDock() {
        DispatchQueue.main.async {
            guard let url = self.imageURL(), let img = NSImage(contentsOf: url) else { return }
            NSApp?.applicationIconImage = img
            let bundlePath = Bundle.main.bundlePath
            if bundlePath.hasSuffix(".app") {
                NSWorkspace.shared.setIcon(img, forFile: bundlePath, options: [])
            }
            let installedPath = "/Applications/Diver.app"
            if installedPath != bundlePath, FileManager.default.fileExists(atPath: installedPath) {
                NSWorkspace.shared.setIcon(img, forFile: installedPath, options: [])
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

    static let eldritch = DiverTheme(
        id: "eldritch",
        name: "Eldritch",
        background: Color(hex: "#212337"),
        surface: Color(hex: "#1B1D2E"),
        sidebar: Color(hex: "#171928"),
        border: Color(hex: "#323449"),
        textPrimary: Color(hex: "#EBFAFA"),
        textSecondary: Color(hex: "#7081D0"),
        accent: Color(hex: "#37F499"),
        folderAccent: Color(hex: "#04D1F9"),
        selection: Color(hex: "#37F499").opacity(0.18)
    )

    static let abyssalDiver = DiverTheme(
        id: "abyssal-diver",
        name: "Abyssal Diver",
        background: Color(hex: "#0B1220"),
        surface: Color(hex: "#0F192B"),
        sidebar: Color(hex: "#080E1A"),
        border: Color(hex: "#1E324D"),
        textPrimary: Color(hex: "#E6F4FF"),
        textSecondary: Color(hex: "#6D8EB5"),
        accent: Color(hex: "#37F499"),
        folderAccent: Color(hex: "#22D3EE"),
        selection: Color(hex: "#22D3EE").opacity(0.20)
    )

    static let catppuccinMocha = DiverTheme(
        id: "catppuccin-mocha",
        name: "Catppuccin Mocha",
        background: Color(hex: "#1E1E2E"),
        surface: Color(hex: "#181825"),
        sidebar: Color(hex: "#11111B"),
        border: Color(hex: "#313244"),
        textPrimary: Color(hex: "#CDD6F4"),
        textSecondary: Color(hex: "#A6ADC8"),
        accent: Color(hex: "#CBA6F7"),
        folderAccent: Color(hex: "#89B4FA"),
        selection: Color(hex: "#CBA6F7").opacity(0.20)
    )

    static let dracula = DiverTheme(
        id: "dracula",
        name: "Dracula",
        background: Color(hex: "#282A36"),
        surface: Color(hex: "#21222C"),
        sidebar: Color(hex: "#191A21"),
        border: Color(hex: "#44475A"),
        textPrimary: Color(hex: "#F8F8F2"),
        textSecondary: Color(hex: "#6272A4"),
        accent: Color(hex: "#50FA7B"),
        folderAccent: Color(hex: "#BD93F9"),
        selection: Color(hex: "#BD93F9").opacity(0.22)
    )

    static let rosePine = DiverTheme(
        id: "rose-pine",
        name: "Rosé Pine",
        background: Color(hex: "#191724"),
        surface: Color(hex: "#1F1D2E"),
        sidebar: Color(hex: "#14121D"),
        border: Color(hex: "#26233A"),
        textPrimary: Color(hex: "#E0DEF4"),
        textSecondary: Color(hex: "#908CAA"),
        accent: Color(hex: "#EBBCBA"),
        folderAccent: Color(hex: "#9CCFD8"),
        selection: Color(hex: "#EBBCBA").opacity(0.18)
    )

    static let tokyoNight = DiverTheme(
        id: "tokyo-night",
        name: "Tokyo Night",
        background: Color(hex: "#1A1B26"),
        surface: Color(hex: "#16161E"),
        sidebar: Color(hex: "#13141A"),
        border: Color(hex: "#292E42"),
        textPrimary: Color(hex: "#C0CAF5"),
        textSecondary: Color(hex: "#565F89"),
        accent: Color(hex: "#7AA2F7"),
        folderAccent: Color(hex: "#7DCFFF"),
        selection: Color(hex: "#7AA2F7").opacity(0.20)
    )

    static let kanagawaWave = DiverTheme(
        id: "kanagawa-wave",
        name: "Kanagawa Wave",
        background: Color(hex: "#1F1F28"),
        surface: Color(hex: "#1A1A22"),
        sidebar: Color(hex: "#16161D"),
        border: Color(hex: "#363646"),
        textPrimary: Color(hex: "#DCD7BA"),
        textSecondary: Color(hex: "#727169"),
        accent: Color(hex: "#E6C384"),
        folderAccent: Color(hex: "#7E9CD8"),
        selection: Color(hex: "#7E9CD8").opacity(0.22)
    )

    static let gruvboxDark = DiverTheme(
        id: "gruvbox-dark",
        name: "Gruvbox Dark",
        background: Color(hex: "#282828"),
        surface: Color(hex: "#222222"),
        sidebar: Color(hex: "#1D2021"),
        border: Color(hex: "#3C3836"),
        textPrimary: Color(hex: "#EBDBB2"),
        textSecondary: Color(hex: "#A89984"),
        accent: Color(hex: "#FABD2F"),
        folderAccent: Color(hex: "#8EC07C"),
        selection: Color(hex: "#FABD2F").opacity(0.20)
    )

    static let nord = DiverTheme(
        id: "nord",
        name: "Nord",
        background: Color(hex: "#2E3440"),
        surface: Color(hex: "#292E39"),
        sidebar: Color(hex: "#242933"),
        border: Color(hex: "#434C5E"),
        textPrimary: Color(hex: "#ECEFF4"),
        textSecondary: Color(hex: "#9AA5B8"),
        accent: Color(hex: "#88C0D0"),
        folderAccent: Color(hex: "#81A1C1"),
        selection: Color(hex: "#88C0D0").opacity(0.22)
    )

    static let everforestDark = DiverTheme(
        id: "everforest-dark",
        name: "Everforest Dark",
        background: Color(hex: "#272E33"),
        surface: Color(hex: "#232A2E"),
        sidebar: Color(hex: "#1E2326"),
        border: Color(hex: "#3C4841"),
        textPrimary: Color(hex: "#D3C6AA"),
        textSecondary: Color(hex: "#859289"),
        accent: Color(hex: "#A7C080"),
        folderAccent: Color(hex: "#7FBBB3"),
        selection: Color(hex: "#A7C080").opacity(0.20)
    )

    static let oxocarbon = DiverTheme(
        id: "oxocarbon",
        name: "Oxocarbon",
        background: Color(hex: "#161616"),
        surface: Color(hex: "#1C1C1C"),
        sidebar: Color(hex: "#111111"),
        border: Color(hex: "#393939"),
        textPrimary: Color(hex: "#F2F4F8"),
        textSecondary: Color(hex: "#8D8D8D"),
        accent: Color(hex: "#EE5396"),
        folderAccent: Color(hex: "#33B1FF"),
        selection: Color(hex: "#EE5396").opacity(0.20)
    )

    static let vesper = DiverTheme(
        id: "vesper",
        name: "Vesper",
        background: Color(hex: "#101010"),
        surface: Color(hex: "#161616"),
        sidebar: Color(hex: "#0C0C0C"),
        border: Color(hex: "#282828"),
        textPrimary: Color(hex: "#F0F0F0"),
        textSecondary: Color(hex: "#7E7E7E"),
        accent: Color(hex: "#FFC799"),
        folderAccent: Color(hex: "#99FFE4"),
        selection: Color(hex: "#FFC799").opacity(0.20)
    )

    static let catppuccinLatte = DiverTheme(
        id: "catppuccin-latte",
        name: "Catppuccin Latte",
        isLight: true,
        background: Color(hex: "#EFF1F5"),
        surface: Color(hex: "#E6E9EF"),
        sidebar: Color(hex: "#DCE0E8"),
        border: Color(hex: "#BCC0CC"),
        textPrimary: Color(hex: "#4C4F69"),
        textSecondary: Color(hex: "#6C6F85"),
        accent: Color(hex: "#8839EF"),
        folderAccent: Color(hex: "#1E66F5"),
        selection: Color(hex: "#8839EF").opacity(0.16)
    )

    static let rosePineDawn = DiverTheme(
        id: "rose-pine-dawn",
        name: "Rosé Pine Dawn",
        isLight: true,
        background: Color(hex: "#FAF4ED"),
        surface: Color(hex: "#F2E9E1"),
        sidebar: Color(hex: "#EDE3DA"),
        border: Color(hex: "#DFDAD9"),
        textPrimary: Color(hex: "#575279"),
        textSecondary: Color(hex: "#797593"),
        accent: Color(hex: "#B4637A"),
        folderAccent: Color(hex: "#286983"),
        selection: Color(hex: "#B4637A").opacity(0.16)
    )

    static let tokyoNightDay = DiverTheme(
        id: "tokyo-night-day",
        name: "Tokyo Night Day",
        isLight: true,
        background: Color(hex: "#E1E2E7"),
        surface: Color(hex: "#D5D6DB"),
        sidebar: Color(hex: "#CBCCD1"),
        border: Color(hex: "#B4B5B9"),
        textPrimary: Color(hex: "#3760BF"),
        textSecondary: Color(hex: "#6172B0"),
        accent: Color(hex: "#2E7DE9"),
        folderAccent: Color(hex: "#007197"),
        selection: Color(hex: "#2E7DE9").opacity(0.16)
    )

    static let gruvboxLight = DiverTheme(
        id: "gruvbox-light",
        name: "Gruvbox Light",
        isLight: true,
        background: Color(hex: "#FBF1C7"),
        surface: Color(hex: "#F2E5BC"),
        sidebar: Color(hex: "#EBDBB2"),
        border: Color(hex: "#D5C4A1"),
        textPrimary: Color(hex: "#3C3836"),
        textSecondary: Color(hex: "#665C54"),
        accent: Color(hex: "#B57614"),
        folderAccent: Color(hex: "#427B58"),
        selection: Color(hex: "#B57614").opacity(0.16)
    )

    static let abyssalDaylight = DiverTheme(
        id: "abyssal-daylight",
        name: "Abyssal Daylight",
        isLight: true,
        background: Color(hex: "#F2F7FB"),
        surface: Color(hex: "#E6F0F8"),
        sidebar: Color(hex: "#DCE9F4"),
        border: Color(hex: "#BDD2E6"),
        textPrimary: Color(hex: "#0F223A"),
        textSecondary: Color(hex: "#4A6685"),
        accent: Color(hex: "#0D9488"),
        folderAccent: Color(hex: "#0284C7"),
        selection: Color(hex: "#0D9488").opacity(0.16)
    )

    static let all: [DiverTheme] = [
        .eldritch,
        .abyssalDiver,
        .catppuccinMocha,
        .dracula,
        .rosePine,
        .tokyoNight,
        .kanagawaWave,
        .gruvboxDark,
        .nord,
        .everforestDark,
        .oxocarbon,
        .vesper,
        .catppuccinLatte,
        .rosePineDawn,
        .tokyoNightDay,
        .gruvboxLight,
        .abyssalDaylight
    ]

    static var darkThemes: [DiverTheme] { all.filter { !$0.isLight } }
    static var lightThemes: [DiverTheme] { all.filter { $0.isLight } }

    static func find(id: String) -> DiverTheme? {
        let normalized = id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return all.first {
            $0.id == normalized || $0.name.lowercased() == normalized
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
