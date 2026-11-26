import Foundation
import AppKit
import SwiftUI
import DiverCore

enum WorkspaceField {
    case location
    case filter
}

@MainActor
final class WorkspaceController: ObservableObject {
    let operations = FileOperations()
    let left = BrowserSession()
    let right = BrowserSession(
        url: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents")
    )

    @Published var split = false
    @Published var focusRight = false
    @Published var viewMode: DiverViewMode = .grid
    @Published var leftSelection: Set<URL> = []
    @Published var rightSelection: Set<URL> = []
    @Published var locationText = ""
    @Published var focusRequest: WorkspaceField?
    @Published var isTextFieldFocused = false
    @Published private(set) var showHidden = false

    private var cutURLs: Set<URL> = []

    var activeSession: BrowserSession {
        (split && focusRight) ? right : left
    }

    var activeSelection: Set<URL> {
        (split && focusRight) ? rightSelection : leftSelection
    }

    var selectedURLs: [URL] {
        activeSession.store.visibleItems
            .filter { activeSelection.contains($0.url) }
            .map(\.url)
    }

    func setSelection(_ urls: Set<URL>) {
        if split && focusRight {
            rightSelection = urls
        } else {
            leftSelection = urls
        }
    }

    private func clearActiveSelection() {
        setSelection([])
    }

    func toggleSplit() {
        split.toggle()
    }

    func cyclePane(_ direction: Int) {
        guard split else { return }
        if direction > 0 {
            focusRight = true
        } else {
            focusRight = false
        }
    }

    func focus(_ field: WorkspaceField) {
        focusRequest = field
    }

    func navigate(to url: URL) {
        activeSession.navigate(to: url)
        clearActiveSelection()
    }

    func goBack() {
        activeSession.goBack()
        clearActiveSelection()
    }

    func goForward() {
        activeSession.goForward()
        clearActiveSelection()
    }

    func goUp() {
        activeSession.goUp()
        clearActiveSelection()
    }

    func goHome() {
        activeSession.goHome()
        clearActiveSelection()
    }

    func refresh() {
        activeSession.store.refresh()
    }

    func setViewMode(_ mode: DiverViewMode) {
        viewMode = mode
    }

    func setHidden(_ value: Bool) {
        if left.store.showHidden != value { left.store.showHidden = value }
        if right.store.showHidden != value { right.store.showHidden = value }
        showHidden = value
    }

    func toggleHidden() {
        setHidden(!showHidden)
    }

    func quickLook() {
        QuickLookController.shared.toggle(selectedURLs)
    }

    func selectAll() {
        setSelection(Set(activeSession.store.visibleItems.map(\.url)))
    }

    func newFolder() {
        operations.newFolder(in: activeSession.store.url, named: "New Folder")
    }

    func renameSelected() {
        guard selectedURLs.count == 1 else {
            operations.message = "Select one item to rename"
            return
        }
        let url = selectedURLs[0]
        let alert = NSAlert()
        alert.messageText = "Rename \(url.lastPathComponent)"
        alert.addButton(withTitle: "Rename")
        alert.addButton(withTitle: "Cancel")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = url.lastPathComponent
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        operations.rename(url, to: field.stringValue)
    }

    func duplicateSelection() {
        operations.duplicate(selectedURLs)
    }

    func trashSelection() {
        operations.trash(selectedURLs)
    }

    func copySelection(cut: Bool = false) {
        let urls = selectedURLs
        guard !urls.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(urls.map { $0 as NSURL })
        cutURLs = cut ? Set(urls) : []
        operations.message = cut
            ? "Cut \(urls.count) item\(urls.count == 1 ? "" : "s")"
            : "Copied \(urls.count) item\(urls.count == 1 ? "" : "s")"
    }

    func paste() {
        guard let objects = NSPasteboard.general.readObjects(forClasses: [NSURL.self], options: nil) else {
            return
        }
        let urls = objects.compactMap { $0 as? URL }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        guard !urls.isEmpty else { return }
        let destination = activeSession.store.url
        let shouldMove = !cutURLs.isEmpty && Set(urls).isSubset(of: cutURLs)
        if shouldMove {
            operations.move(urls, to: destination)
        } else {
            operations.copy(urls, to: destination)
        }
        cutURLs.removeAll()
    }

    func closeWindow() {
        NSApp.keyWindow?.close()
    }
}
