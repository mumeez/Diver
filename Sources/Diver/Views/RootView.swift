import SwiftUI
import DiverCore

struct RootView: View {
    @EnvironmentObject private var themeStore: ThemeStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        WorkspaceView()
            .environment(\.diverTheme, themeStore.activeTheme(for: colorScheme))
            .frame(minWidth: 980, minHeight: 640)
    }
}
