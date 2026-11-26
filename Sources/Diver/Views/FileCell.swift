import SwiftUI
import AppKit
import DiverCore

struct FileCell: View {
    @Environment(\.diverTheme) private var theme
    let item: FileItem
    let isSelected: Bool
    let activate: () -> Void
    let select: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                .resizable()
                .scaledToFit()
                .frame(width: 48, height: 48)
            Text(item.name)
                .font(.caption)
                .lineLimit(2)
                .multilineTextAlignment(.center)
            Text(item.kind)
                .font(.caption2)
                .foregroundStyle(Color(hex: theme.tokens.textMuted))
                .lineLimit(1)
        }
        .padding(8)
        .frame(width: 108, height: 112)
        .background(
            Color(hex: isSelected ? theme.tokens.selection : theme.tokens.surface),
            in: RoundedRectangle(cornerRadius: 8)
        )
        .contentShape(RoundedRectangle(cornerRadius: 8))
        .onTapGesture(count: 2, perform: activate)
        .onTapGesture(perform: select)
        .draggable(item.url)
    }
}
