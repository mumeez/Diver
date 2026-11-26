import SwiftUI
import DiverCore

struct StatusBarView: View {
    @ObservedObject var store: DirectoryStore
    let selection: Set<URL>
    @Environment(\.diverTheme) private var theme

    private var selectedSize: Int64 {
        store.visibleItems
            .filter { selection.contains($0.url) }
            .reduce(0) { $0 + $1.size }
    }

    private var freeSpace: String {
        let values = try? store.url.resourceValues(
            forKeys: [.volumeAvailableCapacityForImportantUsageKey]
        )
        let bytes = values?.volumeAvailableCapacityForImportantUsage ?? 0
        return "\(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)) free"
    }

    var body: some View {
        HStack(spacing: 12) {
            Text("\(store.visibleItems.count) items")
            if !selection.isEmpty {
                Text(
                    "\(selection.count) selected · \(ByteCountFormatter.string(fromByteCount: selectedSize, countStyle: .file))"
                )
            }
            Spacer()
            ProgressView().controlSize(.small).opacity(store.isLoading ? 1 : 0)
            Text(freeSpace)
        }
        .font(.caption)
        .foregroundStyle(Color(hex: theme.tokens.textSecondary))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(hex: theme.tokens.bgElevated))
    }
}
