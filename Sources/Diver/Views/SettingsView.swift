import SwiftUI
import DiverCore

struct SettingsView: View {
    @EnvironmentObject private var themeStore: ThemeStore

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Theme", selection: Binding(
                    get: { themeStore.selectedID },
                    set: { themeStore.selectedID = $0 }
                )) {
                    ForEach(themeStore.themes) { item in
                        Text(item.name).tag(item.id)
                    }
                }
                Toggle("Follow system appearance", isOn: Binding(
                    get: { themeStore.followsSystem },
                    set: { themeStore.followsSystem = $0 }
                ))
                Text("Dark: \(themeStore.darkThemeID) · Light: \(themeStore.lightThemeID)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section("About") {
                Text("Diver 0.1.0 — M1 scaffold. Nautilus-inspired, native SwiftUI + AppKit.")
                    .font(.caption)
                Text("Split view, six themes, and safe file operations are active. Default folder handler registration is deferred to M6.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(width: 420)
    }
}
