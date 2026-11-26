import Foundation
import Quartz

/// Owns the system Quick Look panel for the Space/toolbar preview action.
/// The data-source conformance is isolated to the main actor because the
/// preview items are UI state.
@MainActor
public final class QuickLookController: NSObject {
    public static let shared = QuickLookController()

    private var panel: QLPreviewPanel?
    private var items: [URL] = []

    public func toggle(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        items = urls
        guard let previewPanel = QLPreviewPanel.shared() else { return }
        panel = previewPanel
        previewPanel.dataSource = self
        previewPanel.reloadData()
        if previewPanel.isVisible {
            previewPanel.close()
        } else {
            previewPanel.makeKeyAndOrderFront(nil)
        }
    }
}

extension QuickLookController: @MainActor QLPreviewPanelDataSource {
    public func numberOfPreviewItems(in panel: QLPreviewPanel) -> Int {
        items.count
    }

    public func previewPanel(_ panel: QLPreviewPanel, previewItemAt index: Int) -> QLPreviewItem {
        items[index] as NSURL
    }
}
