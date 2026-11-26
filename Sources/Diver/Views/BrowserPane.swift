import SwiftUI
import AppKit
import DiverCore

struct BrowserPane: View {
    @ObservedObject var session: BrowserSession
    @Binding var selection: Set<URL>
    let viewMode: DiverViewMode
    let isFocused: Bool
    let focus: () -> Void

    @EnvironmentObject private var operations: FileOperations
    @Environment(\.diverTheme) private var theme
    @State private var isDropTarget = false

    var body: some View {
        content
            .padding(8)
            .background(Color(hex: isFocused ? theme.tokens.bg : theme.tokens.bgElevated))
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .stroke(
                        isFocused ? Color(hex: theme.tokens.borderActive) : Color.clear,
                        lineWidth: 1
                    )
            }
            .overlay {
                if isDropTarget {
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(hex: theme.tokens.accent), lineWidth: 2)
                        .allowsHitTesting(false)
                }
            }
            .dropDestination(for: URL.self) { urls, _ in
                let copy = NSEvent.modifierFlags.contains(.command)
                operations.move(urls, to: session.store.url, copy: copy)
                return true
            } isTargeted: { targeted in
                isDropTarget = targeted
            }
            .onTapGesture(perform: focus)
    }

    @ViewBuilder private var content: some View {
        let items = session.store.visibleItems
        switch viewMode {
        case .grid:
            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 110), spacing: 12)],
                    spacing: 12
                ) {
                    ForEach(items) { item in
                        FileCell(
                            item: item,
                            isSelected: selection.contains(item.url),
                            activate: { activate(item) },
                            select: { toggle(item) }
                        )
                    }
                }
                .padding(4)
            }
        case .list:
            List(items, id: \.id, selection: $selection) { item in
                HStack(spacing: 8) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                        .resizable()
                        .scaledToFit()
                        .frame(width: 20, height: 20)
                    Text(item.name)
                    Spacer(minLength: 12)
                    Text(item.kind)
                        .foregroundStyle(Color(hex: theme.tokens.textSecondary))
                    Text(ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))
                        .frame(width: 90, alignment: .trailing)
                    if let date = item.modified {
                        Text(date, style: .date)
                            .foregroundStyle(Color(hex: theme.tokens.textMuted))
                            .frame(width: 100, alignment: .trailing)
                    }
                }
                .font(.callout)
                .onTapGesture(count: 2) { activate(item) }
            }
            .listStyle(.inset)
            .scrollContentBackground(.hidden)
            .background(Color(hex: theme.tokens.bg))
        }
    }

    private func activate(_ item: FileItem) {
        if item.isDirectory {
            session.navigate(to: item.url)
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }

    private func toggle(_ item: FileItem) {
        if selection.contains(item.url) {
            selection.remove(item.url)
        } else {
            selection.insert(item.url)
        }
        focus()
    }
}
