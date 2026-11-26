import Foundation
import SwiftUI

public struct ThemeEnvironmentKey: EnvironmentKey {
    public static let defaultValue: Theme = .fallback
}

public extension EnvironmentValues {
    var diverTheme: Theme {
        get { self[ThemeEnvironmentKey.self] }
        set { self[ThemeEnvironmentKey.self] = newValue }
    }
}
