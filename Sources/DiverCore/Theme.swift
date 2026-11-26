import Foundation
import SwiftUI

/// A complete, data-driven theme. Every UI color is a semantic token; views never
/// reference palette names directly.
public struct Theme: Codable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let appearance: Appearance
    public let tokens: Tokens

    public enum Appearance: String, Codable, Sendable {
        case dark
        case light
    }

    public struct Tokens: Codable, Sendable {
        public let bg: String
        public let bgElevated: String
        public let sidebar: String
        public let surface: String
        public let surfaceRaised: String
        public let hover: String
        public let selection: String
        public let border: String
        public let borderActive: String
        public let textPrimary: String
        public let textSecondary: String
        public let textMuted: String
        public let accent: String
        public let accentSecondary: String
        public let destructive: String
        public let success: String
        public let warning: String
        public let info: String
        public let link: String
        public let searchHighlight: String
        public let focusRing: String
    }

    /// Used before bundled themes load and as a safe fallback for malformed data.
    public static let fallback = Theme(
        id: "rose-pine-moon",
        name: "Rosé Pine Moon",
        appearance: .dark,
        tokens: Tokens(
            bg: "#232136", bgElevated: "#2a273f", sidebar: "#2a273f",
            surface: "#2a273f", surfaceRaised: "#393552", hover: "#393552",
            selection: "#44415a", border: "#56526e", borderActive: "#c4a7e7",
            textPrimary: "#e0def4", textSecondary: "#908caa", textMuted: "#6e6a86",
            accent: "#c4a7e7", accentSecondary: "#ea9a97", destructive: "#eb6f92",
            success: "#3e8fb0", warning: "#f6c177", info: "#9ccfd8",
            link: "#9ccfd8", searchHighlight: "#f6c17740", focusRing: "#c4a7e7"
        )
    )
}

public extension Color {
    /// Accepts #RRGGBB and #RRGGBBAA.
    init(hex: String) {
        var value: UInt64 = 0
        let raw = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        let digits = raw.count == 6 ? raw + "FF" : raw
        Scanner(string: digits).scanHexInt64(&value)
        let r = Double((value >> 24) & 0xFF) / 255
        let g = Double((value >> 16) & 0xFF) / 255
        let b = Double((value >> 8) & 0xFF) / 255
        let a = Double(value & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}
