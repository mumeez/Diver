import SwiftUI
import DiverCore

struct ThemeSwitcher: View {
    @EnvironmentObject private var store: ThemeStore
    @Environment(\.diverTheme) private var theme
    @State private var isPresented = false

    var body: some View {
        Button { isPresented.toggle() } label: {
            Label("Theme", systemImage: "paintpalette")
        }
        .help("Switch theme")
        .popover(isPresented: $isPresented) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Appearance")
                    .font(.headline)

                Toggle("Follow system", isOn: Binding(
                    get: { store.followsSystem },
                    set: { store.followsSystem = $0 }
                ))

                Divider()

                ForEach(store.themes) { item in
                    Button {
                        store.selectedID = item.id
                        store.followsSystem = false
                        isPresented = false
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(Color(hex: item.tokens.accent))
                                .frame(width: 14, height: 14)
                            Text(item.name)
                            Spacer()
                            Image(systemName: item.appearance == .light ? "sun.max" : "moon")
                                .foregroundStyle(Color(hex: theme.tokens.textMuted))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .frame(width: 250)
        }
    }
}
