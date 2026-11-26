import SwiftUI
import DiverCore

struct SidebarView: View {
    @Environment(\.diverTheme) private var theme
    let onSelect: (Place) -> Void
    @State private var places = Places.defaults()
    @State private var volumes = Places.volumes()

    var body: some View {
        List {
            Section("Places") {
                ForEach(places) { place in
                    Button { onSelect(place) } label: {
                        Label(place.name, systemImage: place.symbol)
                    }
                    .buttonStyle(.plain)
                }
            }
            Section("Volumes") {
                ForEach(volumes) { place in
                    Button { onSelect(place) } label: {
                        Label(place.name, systemImage: place.symbol)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .listStyle(.sidebar)
        .frame(minWidth: 200, idealWidth: 220)
        .background(Color(hex: theme.tokens.sidebar))
    }
}
