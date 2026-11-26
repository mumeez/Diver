import SwiftUI
import DiverCore

@main
struct DiverApp: App {
    @StateObject private var themeStore: ThemeStore
    @StateObject private var workspace: WorkspaceController

    @MainActor
    init() {
        _themeStore = StateObject(wrappedValue: ThemeStore())
        _workspace = StateObject(wrappedValue: WorkspaceController())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(themeStore)
                .environmentObject(workspace)
                .environmentObject(workspace.operations)
        }
        .commands {
            DiverCommands(workspace: workspace)
        }
        Settings {
            SettingsView()
                .environmentObject(themeStore)
        }
    }
}
