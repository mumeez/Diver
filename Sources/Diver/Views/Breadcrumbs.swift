import SwiftUI
import DiverCore

struct Breadcrumbs: View {
    @Environment(\.diverTheme) private var theme
    let url: URL
    let onNavigate: (URL) -> Void

    private var chain: [URL] {
        var result: [URL] = [URL(fileURLWithPath: "/")]
        var current = result[0]
        for component in url.pathComponents.dropFirst() {
            current = current.appendingPathComponent(component)
            result.append(current)
        }
        return result
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(chain, id: \.self) { item in
                if item != chain.first {
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(Color(hex: theme.tokens.textMuted))
                }
                Button {
                    onNavigate(item)
                } label: {
                    Text(item == chain.first ? "Macintosh HD" : item.lastPathComponent)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                .help(item.path)
            }
        }
    }
}
